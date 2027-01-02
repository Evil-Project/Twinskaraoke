import Foundation

/// The website's year, the same for everyone. A plain file on the storage
/// host, refreshed while the year's numbers settle, so none of them are built
/// into the app. Unknown fields are ignored.
nonisolated struct KaraokeSiteRecap: Codable, Equatable, Sendable {
    let year: Int
    let hours: Double
    let plays: Int
    let listeners: Int
    /// Plays per genre, highest first.
    let genres: [Count]
    /// Plays per cover artist.
    let singers: [Count]
    let topSongs: [TopSong]
    let traffic: Traffic
    /// Covers sung this year, by who sang them.
    let covers: [Count]
    let artworkCount: Int
    /// Higher than `artworks.count`, which has one artwork for some of them.
    let artistCount: Int
    let artworks: [Artwork]
    let soundbiteCount: Int
    let soundbitePlays: Int
    let soundbitesByRachinova: Int
    /// In the order they play.
    let soundbites: [Soundbite]
    let karaokeVideoCount: Int
    let videoThumbnails: [String]
    let radio: Radio?
    /// In the order they play.
    let quotes: [Quote]
    let playlistCount: Int
    let privatePlaylistCount: Int
    let playlistSongCount: Int
    let topPlaylist: Playlist?
    let playlistCovers: [String]
    let playlistFavorite: Count?
    /// Pictures of the people thanked, by Discord username.
    let avatars: [String: String]

    nonisolated struct Count: Codable, Equatable, Sendable {
        let name: String
        let count: Int
    }

    nonisolated struct TopSong: Codable, Equatable, Sendable {
        let title: String
        let artist: String?
        let coverArtist: String
        let imageUrl: String?
        let plays: Int
    }

    nonisolated struct Traffic: Codable, Equatable, Sendable {
        let requests: Int
        let bytes: Double
        let threats: Int
        let countries: Int
        let topCountries: [Country]
    }

    nonisolated struct Country: Codable, Equatable, Sendable {
        let name: String
        let requests: Int
    }

    nonisolated struct Artwork: Codable, Equatable, Sendable {
        let artist: String
        let imageUrl: String
    }

    nonisolated struct Soundbite: Codable, Equatable, Sendable {
        /// `neuro`, `evil`, `vedal` or `other`.
        let who: String
        let text: String
        /// How long to play it.
        let seconds: Double
        let audioUrl: String

        /// Some links contain spaces and the rest are already encoded.
        var playbackURL: URL? { URL(string: audioUrl.replacing(" ", with: "%20")) }
    }

    nonisolated struct Radio: Codable, Equatable, Sendable {
        let onAirSince: String
        let hours: Double
        let averageListeners: Int
        let mostListeners: Int
        let mostListenersOn: String
        let songsPlayed: Int
        let songsRequested: Int
        let mostRequested: String
        /// The hours 0 to 23 in Eastern time; shown as such.
        let listenersByHour: [Double]
    }

    nonisolated struct Quote: Codable, Equatable, Sendable {
        let evil: Bool
        let text: String
        let date: String
        let upvotes: Int
        /// Where to stop: some videos run on after the quote.
        let seconds: Double
        /// An HLS stream.
        let videoUrl: String
        let submitter: String?
    }

    nonisolated struct Playlist: Codable, Equatable, Sendable {
        let name: String
        let createdBy: String
        let plays: Int
        let imageUrl: String
    }
}
