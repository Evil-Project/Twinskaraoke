import Foundation
import Observation

@MainActor
@Observable
final class HomeViewModel {
    var trending: [Song] = []
    var latest: [Song] = []
    var isLoading = false
    var loadError: String?

    func fetch() {
        guard !isLoading, loadError != nil || (trending.isEmpty && latest.isEmpty) else { return }
        isLoading = true
        loadError = nil
        Task { [weak self] in
            guard let self else { return }
            defer { isLoading = false }
            // A failed shelf shouldn't hide the other one, even during a retry.
            async let trendingResult = try? KaraokeAPIClient.trendingSongs(take: 24)
            async let latestResult = try? KaraokeAPIClient.latestReleases(take: 24)
            let (songs, releases) = await (trendingResult, latestResult)
            if let songs { trending = songs }
            if let releases { latest = releases }
            if songs == nil || releases == nil {
                loadError = String(localized: "Check your connection and try again.")
            }
        }
    }
}
