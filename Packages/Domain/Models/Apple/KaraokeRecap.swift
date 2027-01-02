import Foundation

/// A listener's year on the website, as `GET /api/user/recap` returns it.
///
/// The endpoint is newer than the published API reference, so the fields come
/// from the website's own recap page. Unknown fields are ignored: more slides
/// may come later.
nonisolated struct KaraokeRecap: Codable, Equatable, Sendable {
    let username: String
    let avatarUrl: String?
    let year: Int
    let minutesListened: Int
    let plays: Int
    /// Minutes per cover artist or group, highest first.
    let coverArtists: [CoverArtist]
    /// Up to five covers, most played first.
    let topSongs: [TopSong]
    /// Minutes for the hours 0 to 23 in Eastern time (America/New_York).
    let hourlyMinutes: [Double]
    let streakStart: String
    let streakEnd: String
    /// Every day with at least one play, in order, as plain `yyyy-MM-dd` days.
    let activeDays: [String]
    /// One letter per active day: N Neuro, E Evil, B both, O someone else.
    let daySingers: String?
    /// The last day the calendar shows.
    let lastDay: String
    /// Nil for listeners with too few Daily Bandle games.
    let bandle: Bandle?
    /// Every badge unlocked that year, rarest first. Missing from older answers.
    let badges: [Badge]?
    /// Nil when the recap can't be shared.
    let shareCode: String?

    nonisolated struct CoverArtist: Codable, Equatable, Sendable {
        let name: String
        let minutes: Int
    }

    nonisolated struct TopSong: Codable, Equatable, Sendable {
        let songId: String
        let title: String
        /// The original artist; can be empty.
        let artist: String?
        let coverArtist: String
        let imageUrl: String?
        let audioUrl: String?
        let plays: Int
        let minutes: Int
    }

    nonisolated struct Badge: Codable, Equatable, Sendable {
        let name: String
        /// 0 Common, 1 Rare, 2 Epic, 3 Legendary.
        let rarity: Int
        /// Nil for hidden badges.
        let requirement: String?
        let imageUrl: String?
    }

    nonisolated struct Bandle: Codable, Equatable, Sendable {
        let played: Int
        /// Wins on the first to the sixth try.
        let winsByTry: [Int]
        let bestStreak: Int
    }

    /// Whether there is enough here to tell a story, by the website's rule.
    var isPlayable: Bool {
        minutesListened > 0 && !topSongs.isEmpty && !coverArtists.isEmpty && hourlyMinutes.count == 24
    }

    var shareURL: URL? {
        guard let shareCode, !shareCode.isEmpty else { return nil }
        return URL(string: "https://neurokaraoke.com/recap")?.appending(path: shareCode)
    }
}

nonisolated extension KaraokeRecap.TopSong {
    /// Some links contain spaces and others are already encoded, so only the
    /// spaces are encoded. Follows the app's storage host, for its mirror.
    var playbackURL: URL? {
        guard let audioUrl, !audioUrl.isEmpty,
              var components = URLComponents(string: audioUrl.replacing(" ", with: "%20"))
        else { return nil }
        if components.host == "storage.neurokaraoke.com" {
            components.host = URL(string: StorageHost.base)?.host()
        }
        return components.url
    }
}
