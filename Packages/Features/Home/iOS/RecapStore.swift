import Foundation
import Observation
import UIKit

/// The signed-in listener's recap and where the app still points to it.
///
/// A recap is announced quietly: a card on Home until it is dismissed or
/// watched, a dot on the avatar until Account is opened, and a row in Account
/// that stays. Each is remembered per account and per year, so next year's
/// recap is announced again and one account never answers for another.
@MainActor
@Observable
final class RecapStore {
    static let shared = RecapStore(
        service: .forApp(isActive: FeatureSwitches.isRecapActive && !AppRuntime.isUITestMode),
        defaults: AppRuntime.isUITestMode ? nil : .standard
    )
    /// A new version announces the recap to everyone again, as for the badges.
    static let storageKey = "nk.recap.v2"
    private static let oldStorageKey = "nk.recap.v1"
    /// How long an answer without a recap holds while the app stays open.
    static let retryInterval: TimeInterval = 3600

    struct Service {
        /// Nil while the account can't be told (locked Keychain).
        var account: @Sendable () async -> HomeAccount?
        /// Nil when the account has no recap.
        var recap: @Sendable () async throws -> KaraokeRecap?

        static let live = Service(account: HomeViewModel.liveAccountIdentity, recap: KaraokeAPIClient.userRecap)
        /// Never shows a recap and never asks for one: UI tests have no account,
        /// and `FeatureSwitches.isRecapActive` can be off.
        static let empty = Service(account: { .signedOut }, recap: { nil })

        static func forApp(isActive: Bool) -> Service { isActive ? .live : .empty }
    }

    /// The last year each announcement was used up.
    private struct Progress: Codable, Equatable {
        var cardYear: Int?
        var dotYear: Int?
        var watchedYear: Int?
    }

    private(set) var recap: KaraokeRecap?
    /// It is known whether this account has a recap, or can't be for now.
    private(set) var hasAnswer = false
    private var progress = Progress()

    @ObservationIgnored private let service: Service
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private var account: HomeAccount?
    @ObservationIgnored private var hasLoaded = false
    @ObservationIgnored private var generation = 0
    /// When the server was last asked for a recap.
    @ObservationIgnored private var lastAsked: Date?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    init(service: Service, defaults: UserDefaults?) {
        self.service = service
        self.defaults = defaults
        defaults?.removeObject(forKey: Self.oldStorageKey)
    }

    var showsHomeCard: Bool { isUnused(progress.cardYear) }
    var showsAccountDot: Bool { isUnused(progress.dotYear) }
    var isNew: Bool { isUnused(progress.watchedYear) }

    /// Asks once per launch, then again only through `returnedToApp`. A failed
    /// attempt is silent and tried again the next time a screen that shows the
    /// recap appears.
    func loadIfNeeded() async {
        observeSessionChanges()
        guard !hasLoaded else { return }
        await load()
    }

    /// Recaps are released while people have the app open, so one that wasn't
    /// there yet is asked for again when they come back to it.
    func returnedToApp(at now: Date = .now) async {
        guard recap == nil, let lastAsked, now.timeIntervalSince(lastAsked) >= Self.retryInterval else { return }
        await load(at: now)
    }

    func dismissHomeCard() { update { $0.cardYear = $1 } }

    func accountOpened() { update { $0.dotYear = $1 } }

    /// Watching answers every announcement.
    func markWatched() {
        update { $0 = Progress(cardYear: $1, dotYear: $1, watchedYear: $1) }
    }

    /// Drops the recap at once when the account changed, then loads the new one.
    func accountMayHaveChanged() async {
        guard let identity = await service.account(), identity != account else { return }
        recap = nil
        hasAnswer = false
        progress = Progress()
        await load()
    }

    private func load(at now: Date = .now) async {
        generation += 1
        let current = generation
        hasLoaded = true
        // Its own task: the screen that asked can go away, and Home and Account
        // share the answer.
        await Task { await load(generation: current, at: now) }.value
    }

    private func load(generation current: Int, at now: Date) async {
        guard let identity = await service.account() else {
            if current == generation { hasLoaded = false }
            return
        }
        guard current == generation else { return }
        account = identity
        guard case .signedIn = identity else {
            recap = nil
            hasAnswer = true
            return
        }
        lastAsked = now
        do {
            let loaded = try await service.recap()
            // The account can change while the request runs; its answer then
            // belongs to nobody on screen.
            let identityNow = await service.account()
            guard current == generation, identityNow == identity else { return }
            progress = savedProgress(for: identity)
            recap = loaded?.isPlayable == true ? loaded : nil
            hasAnswer = true
        } catch {
            guard current == generation else { return }
            hasLoaded = false
            hasAnswer = true
            DebugLogger.log("Recap load failed: \(error)", category: .network)
        }
    }

    private func isUnused(_ year: Int?) -> Bool {
        guard let recap else { return false }
        return year != recap.year
    }

    private func update(_ change: (inout Progress, Int) -> Void) {
        guard let recap, case let .signedIn(identity)? = account else { return }
        var changed = progress
        change(&changed, recap.year)
        guard changed != progress else { return }
        progress = changed
        var all = savedProgress()
        all[identity] = changed
        guard let defaults, let data = try? JSONEncoder().encode(all) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }

    private func savedProgress() -> [String: Progress] {
        guard let data = defaults?.data(forKey: Self.storageKey) else { return [:] }
        return (try? JSONDecoder().decode([String: Progress].self, from: data)) ?? [:]
    }

    private func savedProgress(for account: HomeAccount) -> Progress {
        guard case let .signedIn(identity) = account else { return Progress() }
        return savedProgress()[identity] ?? Progress()
    }

    private func observeSessionChanges() {
        guard observers.isEmpty else { return }
        observers = [
            WatchSessionLink.sessionChanged,
            UIApplication.protectedDataDidBecomeAvailableNotification,
        ].map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in await self?.accountMayHaveChanged() }
            }
        }
        observers.append(NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in await self?.returnedToApp() }
        })
    }
}
