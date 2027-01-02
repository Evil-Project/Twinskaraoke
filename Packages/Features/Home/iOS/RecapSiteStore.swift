import Foundation
import Observation
import UIKit

/// The website's recap, which is the same for everyone, and whether this
/// device has been told about it. It needs no account.
@MainActor
@Observable
final class RecapSiteStore {
    static let storageKey = "nk.recap.site.v1"
    /// The website refreshes its file about this often.
    static let refreshInterval: TimeInterval = 3600

    /// The last year each announcement was used up.
    private struct Progress: Codable, Equatable {
        var cardYear: Int?
        var dotYear: Int?
        var watchedYear: Int?
    }

    private(set) var recap: KaraokeSiteRecap?
    private var progress: Progress

    @ObservationIgnored private let fetch: @Sendable () async throws -> KaraokeSiteRecap?
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private var lastAsked: Date?
    @ObservationIgnored private var observer: NSObjectProtocol?

    /// `fetch` answers nil when there is no recap; that holds for an hour.
    init(defaults: UserDefaults?, fetch: @escaping @Sendable () async throws -> KaraokeSiteRecap?) {
        self.defaults = defaults
        self.fetch = fetch
        progress = defaults?.data(forKey: Self.storageKey)
            .flatMap { try? JSONDecoder().decode(Progress.self, from: $0) } ?? Progress()
    }

    isolated deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }

    static func forApp(isActive: Bool, defaults: UserDefaults?) -> RecapSiteStore {
        RecapSiteStore(defaults: defaults, fetch: { isActive ? try await KaraokeAPIClient.siteRecap() : nil })
    }

    var showsHomeCard: Bool { isUnused(progress.cardYear) }
    var showsAccountDot: Bool { isUnused(progress.dotYear) }
    var isNew: Bool { isUnused(progress.watchedYear) }

    /// Asks at most once an hour. A failed attempt is silent, keeps the recap
    /// that is there and is tried again the next time.
    func loadIfNeeded(at now: Date = .now) async {
        observeReturns()
        if let lastAsked, now.timeIntervalSince(lastAsked) < Self.refreshInterval { return }
        lastAsked = now
        // Its own task: the screen that asked can go away.
        await Task { await load() }.value
    }

    func dismissHomeCard() { update { $0.cardYear = $1 } }

    func accountOpened() { update { $0.dotYear = $1 } }

    func markWatched() { update { $0 = Progress(cardYear: $1, dotYear: $1, watchedYear: $1) } }

    /// Watched from a card that also announces the listener's own recap: the
    /// card stays for that one.
    func markWatchedKeepingCard() {
        update {
            $0.dotYear = $1
            $0.watchedYear = $1
        }
    }

    private func load() async {
        do {
            // Someone may be watching the one that is there.
            if let loaded = try await fetch() { recap = loaded }
        } catch {
            lastAsked = nil
            DebugLogger.log("Site recap load failed: \(error)", category: .network)
        }
    }

    private func isUnused(_ year: Int?) -> Bool {
        guard let recap else { return false }
        return year != recap.year
    }

    private func update(_ change: (inout Progress, Int) -> Void) {
        guard let recap else { return }
        var changed = progress
        change(&changed, recap.year)
        guard changed != progress else { return }
        progress = changed
        guard let defaults, let data = try? JSONEncoder().encode(changed) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }

    private func observeReturns() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in await self?.loadIfNeeded() }
        }
    }
}
