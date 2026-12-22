import AppKit
import AuthenticationServices
import Foundation
import Observation

/// On macOS `ASPresentationAnchor` is an `NSWindow`, where iOS uses a `UIWindow`.
/// That difference is the whole reason this flow needed porting rather than
/// sharing — the rest of the OAuth exchange is platform-neutral.
private final class WebAuthPresentationContextProvider:
    NSObject, ASWebAuthenticationPresentationContextProviding
{
    private let anchor: ASPresentationAnchor

    init(anchor: ASPresentationAnchor) {
        self.anchor = anchor
    }

    func presentationAnchor(for _: ASWebAuthenticationSession) -> ASPresentationAnchor {
        anchor
    }
}

/// Sign-in and account state for the Mac app.
///
/// Offers all three routes the other targets have between them:
/// - QR device pairing (the default), ported from `TVAuthManager`
/// - Username/password against `/api/auth/login`, as on iOS
/// - Discord OAuth via `ASWebAuthenticationSession` with an `NSWindow` anchor
///
/// All three land on the same Keychain-backed `CredentialStore`, and the
/// profile/badge/upload-limit fetch mirrors `TVAuthManager.refreshAccount`.
@MainActor
@Observable
final class MacAuthManager {
    static let shared = MacAuthManager()

    private(set) var isLoggedIn = false
    private(set) var username: String?
    private(set) var userID: String?
    private(set) var avatar: String?
    private(set) var isLoading = false
    var errorMessage: String?

    @ObservationIgnored private var loginGeneration = UUID()
    @ObservationIgnored private var webAuthContinuation: CheckedContinuation<URL, Error>?
    private var webAuthSession: ASWebAuthenticationSession?
    private var webAuthContextProvider: WebAuthPresentationContextProvider?

    // MARK: - Profile

    private(set) var profile: UserProfile?
    private(set) var badges: [AccountBadge] = []
    private(set) var uploadLimits: UploadLimits?
    private(set) var isRefreshingProfile = false
    private(set) var profileError: String?
    /// Bumped by `logout()`. A refresh still in flight from the previous
    /// session must neither apply its results nor clear `isRefreshingProfile`
    /// for the next one, even if the next sign-in returns the same token.
    @ObservationIgnored private var profileRefreshRevision = 0

    /// Fetches profile, badges and upload limits. Mirrors
    /// `TVAuthManager.refreshAccount` — same endpoints, same partial-failure
    /// handling, so one endpoint being down doesn't blank the whole screen.
    func refreshAccount() async {
        guard isLoggedIn, let token = CredentialStore.token, !isRefreshingProfile else { return }
        let revision = profileRefreshRevision
        isRefreshingProfile = true
        profileError = nil
        defer { if profileRefreshRevision == revision { isRefreshingProfile = false } }

        async let fetchedProfile = try? Self.authorizedData(path: "/api/badge/profile")
        async let fetchedLimits = try? Self.authorizedData(path: "/api/user/upload-limits")
        let (profileData, limitsData) = await (fetchedProfile, fetchedLimits)
        guard !Task.isCancelled, profileRefreshRevision == revision,
              isLoggedIn, CredentialStore.token == token else { return }

        var didFail = false
        if let profileData {
            do {
                let response = try JSONDecoder().decode(ProfileResponse.self, from: profileData)
                profile = response.profile
                badges = response.badges ?? []
                if let avatarUrl = response.profile.avatarUrl, !avatarUrl.isEmpty {
                    avatar = avatarUrl
                }
            } catch {
                didFail = true
            }
        } else {
            didFail = true
        }

        if let limitsData {
            do {
                uploadLimits = try JSONDecoder().decode(UploadLimits.self, from: limitsData)
            } catch {
                didFail = true
            }
        } else {
            didFail = true
        }

        if didFail {
            profileError = String(localized: "Some account details couldn't be refreshed. Try again.")
        }
    }

    private static func authorizedData(path: String) async throws -> Data {
        let request = try KaraokeAPIClient.request(path: path)
        return try await KaraokeAPIClient.data(for: request)
    }

    /// Resolved avatar for the toolbar button and profile header. Prefers the
    /// profile payload, falling back to the stored avatar claim.
    ///
    /// The fallback cannot just be `URL(string:)`: `parseJWT` returns the raw
    /// `urn:discord:avatar` claim, which is a bare hash or a storage-relative
    /// path rather than an absolute URL. Only the Discord OAuth path stores a
    /// full CDN URL, so password sign-in, QR sign-in and session restore all
    /// showed the placeholder. Same resolution `UserProfile.avatarURL` uses.
    var avatarURL: URL? {
        if let profile, let url = profile.avatarURL { return url }
        guard let avatar, !avatar.isEmpty else { return nil }
        if let url = URL(string: avatar), url.scheme != nil { return url }
        // A bare 32-hex Discord avatar hash needs the user id to form a CDN URL.
        if let userID, Self.looksLikeDiscordAvatarHash(avatar) {
            return URL(string: "https://cdn.discordapp.com/avatars/\(userID)/\(avatar).png")
        }
        return URL(string: "\(StorageHost.base)\(ArtworkURLBuilder.normalizedPath(avatar))")
    }

    private static func looksLikeDiscordAvatarHash(_ value: String) -> Bool {
        let trimmed = value.hasPrefix("a_") ? String(value.dropFirst(2)) : value
        return trimmed.count == 32 && trimmed.allSatisfy(\.isHexDigit)
    }

    // MARK: - QR pairing state

    private(set) var qrSession: QRSignIn.Session?
    private(set) var qrPhase: QRPhase = .idle
    private(set) var qrError: String?
    @ObservationIgnored private var qrTask: Task<Void, Never>?

    enum QRPhase: Equatable {
        case idle
        case creating
        case waiting
        case completing
        case expired
    }

    private enum Endpoint {
        static var login: String { "\(StorageHost.api)/api/auth/login" }
    }

    // nonisolated: referenced from the ASWebAuthenticationSession completion
    // handler, which macOS invokes on a background XPC queue.
    private nonisolated enum AuthError: LocalizedError {
        case http(Int, String)
        case parse
        case invalidCallback
        case cancelled

        var errorDescription: String? {
            switch self {
            case .http(401, _): String(localized: "Incorrect username or password.")
            case .http(let code, _): String(localized: "The server returned an error (\(code)).")
            case .parse: String(localized: "Couldn't read the server's response.")
            case .invalidCallback: String(localized: "Authentication failed — please try again.")
            case .cancelled: ""
            }
        }
    }

    private init() {
        restoreSession()
    }

    private func restoreSession() {
        guard let token = CredentialStore.token, !token.isEmpty else { return }
        let claims = SessionTokenParser.parseJWT(token)
        isLoggedIn = true
        userID = claims?.id
        username = claims?.username
        avatar = claims?.avatar
    }

    func login(username rawUsername: String, password: String) async {
        guard !isLoading else { return }
        let trimmed = rawUsername.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !password.isEmpty else {
            errorMessage = String(localized: "Please fill in all fields.")
            return
        }

        cancelQRSignIn()
        let generation = UUID()
        loginGeneration = generation
        isLoading = true
        errorMessage = nil
        defer { if loginGeneration == generation { isLoading = false } }

        do {
            guard let url = URL(string: Endpoint.login) else { throw AuthError.parse }
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            // Without this the request inherits URLSession's 60s default, so a
            // stalled connection leaves the sign-in button spinning for a
            // minute. Every other request in this file bounds itself.
            request.timeoutInterval = Self.requestTimeout
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(
                withJSONObject: ["username": trimmed, "password": password]
            )

            let (data, response) = try await URLSession.shared.data(for: request)
            try Task.checkCancellation()
            guard loginGeneration == generation else { return }
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                throw AuthError.http(status, String(data: data, encoding: .utf8) ?? "")
            }
            guard
                let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                let token = json["token"] as? String
            else { throw AuthError.parse }

            try CredentialStore.saveToken(token)
            let claims = SessionTokenParser.parseJWT(token)
            isLoggedIn = true
            userID = claims?.id ?? trimmed
            self.username = claims?.username ?? trimmed
            avatar = claims?.avatar

            FavoritesManager.shared.reload()
        } catch {
            guard loginGeneration == generation else { return }
            if Task.isCancelled || Self.isCancellation(error) { return }
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    // MARK: - Discord OAuth

    func loginWithDiscord() async {
        guard !isLoading, webAuthSession == nil else { return }
        cancelQRSignIn()
        let generation = UUID()
        loginGeneration = generation
        isLoading = true
        errorMessage = nil
        defer { if loginGeneration == generation { isLoading = false } }

        do {
            guard let anchor = Self.activePresentationAnchor() else {
                throw AuthError.invalidCallback
            }
            guard let login = DiscordOAuth() else { throw AuthError.invalidCallback }
            let callbackURL = try await presentWebAuth(url: login.authorizationURL, anchor: anchor)
            try Task.checkCancellation()
            guard loginGeneration == generation else { return }

            guard let code = login.code(from: callbackURL) else { throw AuthError.invalidCallback }
            let service = DiscordOAuthService { try await URLSession.shared.data(for: $0) }
            let discordToken = try await service.exchange(code: code, verifier: login.verifier)
            try Task.checkCancellation()
            guard loginGeneration == generation else { return }
            let nkToken = try await service.sessionToken(for: discordToken)
            try Task.checkCancellation()
            guard loginGeneration == generation else { return }
            let profile = try await service.profile(for: discordToken)
            try Task.checkCancellation()
            guard loginGeneration == generation else { return }

            try CredentialStore.saveToken(nkToken)
            isLoggedIn = true
            userID = profile.id
            username = profile.username
            avatar = profile.avatar
            FavoritesManager.shared.reload()
        } catch {
            guard loginGeneration == generation else { return }
            if Task.isCancelled || Self.isCancellation(error) { return }
            webAuthSession = nil
            webAuthContextProvider = nil
            // A user-cancelled sheet isn't an error worth showing.
            if case AuthError.cancelled = error { return }
            switch error {
            case let DiscordOAuthService.Failure.http(status): errorMessage = AuthError.http(status, "").errorDescription
            case DiscordOAuthService.Failure.parse: errorMessage = AuthError.parse.errorDescription
            default: errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
        }
    }

    private func presentWebAuth(url: URL, anchor: ASPresentationAnchor) async throws -> URL {
        let generation = loginGeneration
        return try await withTaskCancellationHandler {
            try Task.checkCancellation()
            return try await withCheckedThrowingContinuation { continuation in
                webAuthContinuation = continuation
                let session = ASWebAuthenticationSession(
                    url: url, callback: .customScheme(DiscordOAuth.callbackScheme)
                ) { @Sendable [weak self] callbackURL, error in
                    // The system callback may run on an XPC queue.
                    Task { @MainActor [weak self] in
                        guard let self, loginGeneration == generation else { return }
                        if let error {
                            finishWebAuth(.failure(error))
                        } else if let callbackURL {
                            finishWebAuth(.success(callbackURL))
                        } else {
                            finishWebAuth(.failure(AuthError.cancelled))
                        }
                    }
                }
                let provider = WebAuthPresentationContextProvider(anchor: anchor)
                session.presentationContextProvider = provider
                session.prefersEphemeralWebBrowserSession = true
                webAuthContextProvider = provider
                webAuthSession = session
                if !session.start() {
                    finishWebAuth(.failure(AuthError.invalidCallback))
                }
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                guard let self, loginGeneration == generation else { return }
                cancelWebAuth()
            }
        }
    }

    private func finishWebAuth(_ result: Result<URL, Error>) {
        let continuation = webAuthContinuation
        webAuthContinuation = nil
        webAuthSession = nil
        webAuthContextProvider = nil
        continuation?.resume(with: result)
    }

    private func cancelWebAuth() {
        webAuthSession?.cancel()
        finishWebAuth(.failure(CancellationError()))
    }

    func logout() {
        loginGeneration = UUID()
        cancelWebAuth()
        isLoading = false
        // A live pairing code outliving sign-out could complete behind the
        // user and silently sign them back in.
        cancelQRSignIn()
        // Release the refresh guard now: otherwise signing straight back in,
        // while the old session's refresh is still waiting on the network,
        // skipped the new account's profile fetch entirely.
        profileRefreshRevision &+= 1
        isRefreshingProfile = false
        CredentialStore.deleteToken()
        isLoggedIn = false
        username = nil
        userID = nil
        avatar = nil
        errorMessage = nil
        profile = nil
        badges = []
        uploadLimits = nil
        profileError = nil
        FavoritesManager.shared.clear()
    }

    // MARK: - QR device pairing

    /// Requests a pairing code and polls until a signed-in phone approves it.
    /// Safe to call repeatedly; any in-flight attempt is replaced. Ported from
    /// `TVAuthManager` — the Mac has a keyboard, but pairing from a phone that
    /// is already signed in is still the fastest way in.
    func startQRSignIn() {
        guard !isLoading else { return }
        qrTask?.cancel()
        qrError = nil
        qrSession = nil
        qrPhase = .creating
        qrTask = Task { [weak self] in
            await self?.runQRSignIn()
        }
    }

    func cancelQRSignIn() {
        qrTask?.cancel()
        qrTask = nil
        qrSession = nil
        qrPhase = .idle
        qrError = nil
    }

    private func runQRSignIn() async {
        var session: QRSignIn.Session
        do {
            session = try await QRSignIn.createSession()
        } catch {
            guard !Task.isCancelled else { return }
            qrError = Self.friendlyMessage(for: error)
            qrPhase = .idle
            return
        }

        guard !Task.isCancelled else { return }
        qrSession = session
        qrPhase = .waiting

        let start = Date()
        // A single network blip shouldn't discard a code the user is already
        // pointing a phone at; only give up after it keeps failing.
        var consecutiveFailures = 0

        while !Task.isCancelled {
            if session.isExpired {
                qrPhase = .expired
                return
            }

            // Tight while the user is most likely mid-scan, slower after.
            let interval: Double = Date().timeIntervalSince(start) < 30 ? 2 : 5
            try? await Task.sleep(for: .seconds(interval))
            guard !Task.isCancelled else { return }

            do {
                let poll = try await QRSignIn.status(of: session.id)
                guard !Task.isCancelled, qrSession?.id == session.id else { return }
                // The server owns the deadline; the value from createSession is
                // only a placeholder until the first poll lands.
                if let expiresAt = poll.expiresAt, expiresAt != session.expiresAt {
                    session.expiresAt = expiresAt
                    qrSession = session
                }

                switch poll.status {
                case .pending:
                    consecutiveFailures = 0
                case .expired:
                    qrPhase = .expired
                    return
                case let .approved(token):
                    qrPhase = .completing
                    completeQRSignIn(token: token)
                    return
                }
            } catch {
                guard !Task.isCancelled, qrSession?.id == session.id else { return }
                consecutiveFailures += 1
                if consecutiveFailures >= 3 {
                    qrError = Self.friendlyMessage(for: error)
                    qrPhase = .idle
                    return
                }
            }
        }
    }

    private func completeQRSignIn(token: String) {
        // Without readable claims the session would persist with an empty
        // username, so fail loudly rather than half-committing.
        guard let claims = SessionTokenParser.parseJWT(token) else {
            qrError = "That sign-in couldn't be completed. Try again."
            qrPhase = .idle
            return
        }
        do {
            try CredentialStore.saveToken(token)
        } catch {
            // Include the OSStatus: a bare "couldn't save" gave no way to tell
            // a Keychain entitlement problem from a transient failure.
            if case CredentialStore.StoreError.keychain(let status) = error {
                qrError = "Couldn't save your sign-in (Keychain error \(status))."
            } else {
                qrError = "Couldn't save your sign-in. Try again."
            }
            qrPhase = .idle
            return
        }
        isLoggedIn = true
        userID = claims.id
        username = claims.username
        avatar = claims.avatar
        qrSession = nil
        qrPhase = .idle
        // A transient poll failure earlier in this run may have set qrError;
        // leaving it would show a stale error beside a signed-in account.
        qrError = nil
        FavoritesManager.shared.reload()
    }

    private static func friendlyMessage(for error: Error) -> String {
        if let serviceError = error as? QRSignIn.ServiceError {
            return serviceError.errorDescription ?? "Something went wrong. Try again."
        }
        return (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }

    // MARK: - Helpers

    private static let requestTimeout: TimeInterval = 15

    private static func isCancellation(_ error: Error) -> Bool {
        if error is CancellationError || (error as? URLError)?.code == .cancelled { return true }
        let nsError = error as NSError
        return nsError.domain == ASWebAuthenticationSessionErrorDomain
            && nsError.code == ASWebAuthenticationSessionError.Code.canceledLogin.rawValue
    }

    /// macOS equivalent of the iOS anchor lookup: a key `NSWindow` instead of a
    /// key `UIWindow` from the connected scenes.
    private static func activePresentationAnchor() -> ASPresentationAnchor? {
        NSApplication.shared.keyWindow
            ?? NSApplication.shared.mainWindow
            ?? NSApplication.shared.windows.first
    }
}
