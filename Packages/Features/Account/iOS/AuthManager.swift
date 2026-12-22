import AuthenticationServices
import Foundation
import Observation
import SwiftUI
import UIKit

@MainActor
@Observable
final class AuthManager: NSObject {
    private(set) var isLoggedIn = false
    private(set) var currentUsername: String?
    private(set) var currentUserId: String?
    private(set) var currentAvatar: String?
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private(set) var authToken: String?
    private let defaults = UserDefaults.standard
    @ObservationIgnored private var webAuthenticationTask: Task<URL, Error>?
    private var sessionExpiredObserver: NSObjectProtocol?
    private var restorationObservers: [NSObjectProtocol] = []
    private(set) var isRestoringSession = true
    private var loginGeneration = UUID()
    @ObservationIgnored private let requestData: @MainActor (URLRequest) async throws -> (Data, URLResponse)

    private enum K {
        nonisolated static let userId = "nk.userId"
        nonisolated static let username = "nk.username"
        nonisolated static let avatar = "nk.avatar"
        nonisolated static let sessionCommitted = "nk.sessionCommitted"
    }

    /// The committed account's id, readable without an instance: AccountView
    /// mints its own AuthManager per visit, so app-wide stores cannot hold one.
    static var persistedUserID: String? {
        UserDefaults.standard.string(forKey: K.userId)
    }

    private enum Endpoint {
        static var login: String {
            "\(StorageHost.api)/api/auth/login"
        }
    }

    override convenience init() {
        self.init(requestData: { try await URLSession.shared.data(for: $0) })
    }

    init(requestData: @escaping @MainActor (URLRequest) async throws -> (Data, URLResponse)) {
        self.requestData = requestData
        super.init()
        loadPersisted()
        restorationObservers = [UIApplication.didBecomeActiveNotification,
                                UIApplication.protectedDataDidBecomeAvailableNotification].map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, self.isRestoringSession else { return }
                    self.loadPersisted()
                }
            }
        }
        sessionExpiredObserver = NotificationCenter.default.addObserver(
            forName: .karaokeSessionExpired,
            object: nil,
            queue: .main
        ) { @Sendable [weak self] note in
            let expiredToken = note.userInfo?["requestToken"] as? String
            Task { @MainActor [weak self] in
                guard let expiredToken, CredentialStore.token == expiredToken else { return }
                self?.handleExpiredSession()
            }
        }
    }

    isolated deinit {
        // AccountView mints a fresh AuthManager per visit; without removal
        // the block-based observer would accumulate for the app's lifetime.
        restorationObservers.forEach(NotificationCenter.default.removeObserver)
        if let sessionExpiredObserver {
            NotificationCenter.default.removeObserver(sessionExpiredObserver)
        }
    }

    private func handleExpiredSession() {
        guard isLoggedIn else { return }
        logout()
        errorMessage = String(localized: "Your session expired — please sign in again")
    }

    private func loadPersisted() {
        let result = CredentialStore.readToken()
        if case .unavailable(let status) = result {
            isRestoringSession = true
            DebugLogger.log("Session restoration deferred: OSStatus=\(status)", category: .network)
            return
        }
        isRestoringSession = false
        let token = result.token
        let username = defaults.string(forKey: K.username)
        let commitMarker = defaults.object(forKey: K.sessionCommitted) as? Bool
        guard Self.persistedSessionIsComplete(
            token: token,
            username: username,
            commitMarker: commitMarker
        ), let token, let username
        else {
            if token != nil || username != nil || commitMarker != nil {
                clearPersistedSession()
            }
            return
        }
        if commitMarker == nil {
            defaults.set(true, forKey: K.sessionCommitted)
        }
        authToken = token
        currentUsername = username
        currentUserId = defaults.string(forKey: K.userId)
        currentAvatar = defaults.string(forKey: K.avatar)
        isRestoringSession = false
        isLoggedIn = true
    }

    private func commit(token: String, userId: String, username: String, avatar: String?) throws {
        let previousUserID = defaults.string(forKey: K.userId)
        let previousCommitMarker = defaults.object(forKey: K.sessionCommitted)
        defaults.set(false, forKey: K.sessionCommitted)
        do {
            try CredentialStore.saveToken(token)
        } catch {
            if let previousCommitMarker {
                defaults.set(previousCommitMarker, forKey: K.sessionCommitted)
            } else {
                defaults.removeObject(forKey: K.sessionCommitted)
            }
            throw error
        }
        defaults.set(userId, forKey: K.userId)
        defaults.set(username, forKey: K.username)
        defaults.set(avatar, forKey: K.avatar)
        defaults.set(true, forKey: K.sessionCommitted)
        if previousUserID != userId {
            clearAccountScopedState()
        }
        PinnedPlaylistsStore.shared.switchAccount(to: userId)
        authToken = token
        currentUserId = userId
        currentUsername = username
        currentAvatar = avatar
        isRestoringSession = false
        isLoggedIn = true
        isLoading = false
        errorMessage = nil
        // Repopulate what clearAccountScopedState() wipes, so the first song
        // context menu after signing in already knows what is favorited and
        // which playlists are the user's own.
        FavoritesManager.shared.reload()
        UserPlaylistsManager.shared.fetchPlaylists(force: true)
        NotificationCenter.default.post(name: WatchSessionLink.sessionChanged, object: nil)
    }

    func login(username: String, password: String) async {
        guard !isLoading else { return }
        guard !username.isEmpty, !password.isEmpty else {
            errorMessage = String(localized: "Please fill in all fields")
            return
        }
        isLoading = true
        let generation = UUID()
        loginGeneration = generation
        errorMessage = nil
        do {
            let (data, resp) = try await postJSON(
                url: Endpoint.login,
                body: [
                    "username": username,
                    "password": password,
                ]
            )
            try Task.checkCancellation()
            guard loginGeneration == generation else { return }
            guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else {
                let body = String(data: data, encoding: .utf8) ?? ""
                throw AuthError.http((resp as? HTTPURLResponse)?.statusCode ?? 0, body)
            }
            guard
                let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                let token = json["token"] as? String
            else { throw AuthError.parse }
            let parsed = SessionTokenParser.parseJWT(token)
            try commit(
                token: token,
                userId: parsed?.id ?? username,
                username: parsed?.username ?? username,
                avatar: parsed?.avatar
            )
        } catch {
            guard loginGeneration == generation else { return }
            isLoading = false
            if error is CancellationError || (error as? URLError)?.code == .cancelled { return }
            errorMessage = friendlyError(error)
        }
    }

    func loginWithDiscord(using webAuthentication: WebAuthenticationSession) async {
        guard !isLoading, webAuthenticationTask == nil else { return }
        isLoading = true
        let generation = UUID()
        loginGeneration = generation
        errorMessage = nil
        do {
            guard let login = DiscordOAuth() else { throw AuthError.invalidCallback }
            // Held separately so logout can cancel the browser even though the
            // caller's task is not ours to cancel.
            let authTask = Task { @MainActor in
                do {
                    return try await webAuthentication.authenticate(
                        using: login.authorizationURL,
                        callback: .customScheme(DiscordOAuth.callbackScheme),
                        preferredBrowserSession: .ephemeral,
                        additionalHeaderFields: [:]
                    )
                } catch {
                    throw Self.mappedWebAuthenticationError(error)
                }
            }
            webAuthenticationTask = authTask
            let callbackURL = try await withTaskCancellationHandler {
                try await authTask.value
            } onCancel: {
                authTask.cancel()
            }
            try Task.checkCancellation()
            guard loginGeneration == generation else { return }
            webAuthenticationTask = nil
            guard let code = login.code(from: callbackURL) else { throw AuthError.invalidCallback }
            let service = DiscordOAuthService(requestData: requestData)
            let discordToken = try await service.exchange(code: code, verifier: login.verifier)
            try Task.checkCancellation()
            guard loginGeneration == generation else { return }
            let nkToken = try await service.sessionToken(for: discordToken)
            try Task.checkCancellation()
            guard loginGeneration == generation else { return }
            let profile = try await service.profile(for: discordToken)
            try Task.checkCancellation()
            guard loginGeneration == generation else { return }
            try commit(
                token: nkToken,
                userId: profile.id,
                username: profile.username,
                avatar: profile.avatar
            )
        } catch {
            guard loginGeneration == generation else { return }
            webAuthenticationTask = nil
            isLoading = false
            if error is CancellationError || (error as? URLError)?.code == .cancelled { return }
            if case AuthError.cancelled = error { return }
            errorMessage = friendlyError(error)
        }
    }

    private func cancelWebAuthentication() {
        webAuthenticationTask?.cancel()
        webAuthenticationTask = nil
    }

    private static let requestTimeout: TimeInterval = 15

    /// Shared POST-with-JSON-body request: bounded timeout, JSON content
    /// type, optional bearer token. Callers inspect the HTTP status.
    private func postJSON(
        url: String,
        body: [String: Any],
        bearerToken: String? = nil
    ) async throws -> (Data, URLResponse) {
        var req = URLRequest(url: URL(string: url)!)
        req.httpMethod = "POST"
        req.timeoutInterval = Self.requestTimeout
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let bearerToken {
            req.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        return try await requestData(req)
    }

    nonisolated static func mappedWebAuthenticationError(_ error: Error) -> Error {
        let nsError = error as NSError
        if nsError.domain == ASWebAuthenticationSessionErrorDomain,
           nsError.code == ASWebAuthenticationSessionError.Code.canceledLogin.rawValue
        {
            return AuthError.cancelled
        }
        return error
    }

    func approveQRSession(sessionId: String) async throws {
        // Trust the Keychain token, not the in-memory flags, so a stale
        // AuthManager state can't approve a session with the wrong identity.
        guard let token = try CredentialStore.requestToken() else { throw AuthError.notSignedIn }
        let (data, resp) = try await postJSON(
            url: "\(StorageHost.api)/api/auth/approve-qr",
            body: ["sessionId": sessionId],
            bearerToken: token
        )
        guard let http = resp as? HTTPURLResponse, (200 ..< 300).contains(http.statusCode) else {
            throw AuthError.http(
                (resp as? HTTPURLResponse)?.statusCode ?? 0,
                String(data: data, encoding: .utf8) ?? ""
            )
        }
    }

    func logout() {
        isRestoringSession = false
        loginGeneration = UUID()
        cancelWebAuthentication()
        isLoading = false
        errorMessage = nil
        clearPersistedSession()
        clearAccountScopedState()
        authToken = nil
        currentUserId = nil
        currentUsername = nil
        currentAvatar = nil
        isLoggedIn = false
        NotificationCenter.default.post(name: WatchSessionLink.sessionChanged, object: nil)
    }

    /// The persisted session as the watch bridge sees it.
    ///
    /// Reads storage rather than instance state because the bridge outlives any
    /// one `AuthManager` — `AccountView` mints a fresh one per visit — and
    /// because the Keychain is the only trustworthy record of being signed in.
    /// `generation` is filled in by the publisher.
    nonisolated static func persistedDescriptor() -> WatchSessionLink.Descriptor? {
        let defaults = UserDefaults.standard
        let result = CredentialStore.readToken()
        guard case .unavailable = result else {
            return persistedDescriptor(token: result.token, defaults: defaults)
        }
        return nil
    }

    private nonisolated static func persistedDescriptor(token: String?, defaults: UserDefaults) -> WatchSessionLink.Descriptor {
        let username = defaults.string(forKey: K.username)
        guard persistedSessionIsComplete(
            token: token,
            username: username,
            commitMarker: defaults.object(forKey: K.sessionCommitted) as? Bool
        ) else {
            return .signedOut
        }
        return WatchSessionLink.Descriptor(
            isSignedIn: true,
            userID: defaults.string(forKey: K.userId),
            username: username,
            avatar: defaults.string(forKey: K.avatar),
            generation: 0
        )
    }

    nonisolated static func persistedSessionIsComplete(
        token: String?,
        username: String?,
        commitMarker: Bool?
    ) -> Bool {
        guard let token, !token.isEmpty, let username, !username.isEmpty else { return false }
        return commitMarker != false
    }

    private func clearPersistedSession() {
        CredentialStore.deleteToken()
        [K.userId, K.username, K.avatar, K.sessionCommitted].forEach {
            defaults.removeObject(forKey: $0)
        }
        PinnedPlaylistsStore.shared.switchAccount(to: nil)
    }

    private func clearAccountScopedState() {
        FavoritesManager.shared.clear()
        UserPlaylistsManager.shared.clear()
        // Search history is personal too; the next account on this device
        // should not start with the previous one's picks.
        RecentSearchesStore.shared.clear()
        Task { await KaraokeAPIClient.invalidateAccountScopedCaches() }
    }

    private func friendlyError(_ error: Error) -> String {
        if let failure = error as? DiscordOAuthService.Failure {
            switch failure {
            case let .http(status): return friendlyError(AuthError.http(status, ""))
            case .parse: return friendlyError(AuthError.parse)
            }
        }
        if let e = error as? AuthError {
            switch e {
            case .http(401, _): return String(localized: "Invalid username or password")
            case let .http(c, _): return String(localized: "Server error (\(c))")
            case .parse: return String(localized: "Unexpected server response")
            case .invalidCallback: return String(localized: "Authentication failed — try again")
            case .cancelled: return ""
            case .notSignedIn: return String(localized: "You need to sign in first")
            }
        }
        return error.localizedDescription
    }

    enum AuthError: Error {
        case http(Int, String)
        case parse, invalidCallback, cancelled, notSignedIn
    }
}
