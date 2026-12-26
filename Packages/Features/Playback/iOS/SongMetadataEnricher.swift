import Foundation

/// Looks up the artist of a song that starts playing without one.
///
/// Asks for the song by its ID. A title isn't enough: many songs share one,
/// and the first match is often another song.
@MainActor
final class SongMetadataEnricher {
    /// Tests replace it on the shared player to answer without the network.
    var fetchSongs: ([String]) async throws -> [Song]
    /// Songs with a request running or answered, so a song on repeat doesn't
    /// ask again each time it starts over. A failed request takes its song out
    /// again.
    private var requestedIDs = Set<String>()
    /// What the server answered. Kept because the queue still holds the copy
    /// without an artist, which comes back whenever the song plays again.
    private var knownSongs: [String: Song] = [:]

    init(fetchSongs: @escaping ([String]) async throws -> [Song] = { try await KaraokeAPIClient.fetchSongs(ids: $0) }) {
        self.fetchSongs = fetchSongs
    }

    /// Call when `song` starts. `apply` gets the current song with its gaps
    /// filled, always after this method has returned, and never once another
    /// song is playing.
    @discardableResult
    func enrich(
        _ song: Song,
        currentSong: @escaping () -> Song?,
        apply: @escaping (Song) -> Void
    ) -> Task<Void, Never>? {
        guard !song.hasArtistMetadata else { return nil }
        let id = song.id
        guard knownSongs[id] != nil || requestedIDs.insert(id).inserted else { return nil }
        return Task {
            await fetchIfNeeded(id)
            guard let known = knownSongs[id], let current = currentSong(), current.id == id else { return }
            apply(Self.filling(current, from: known))
        }
    }

    /// Keeps the audio address of a song that has one. `audioURL` prefers
    /// `absolutePath` over `oss`, so filling in the first would move a song that
    /// plays from the second to another address, away from its cached audio.
    private static func filling(_ song: Song, from known: Song) -> Song {
        let filled = song.fillingMissingMetadata(from: known)
        guard song.audioURL != nil else { return filled }
        return Song(
            id: filled.id,
            title: filled.title,
            duration: filled.duration,
            absolutePath: song.absolutePath,
            cloudflareID: filled.cloudflareID,
            coverArt: filled.coverArt,
            originalArtists: filled.originalArtists,
            coverArtists: filled.coverArtists,
            userUploaded: filled.userUploaded,
            oss: song.oss,
            order: filled.order
        )
    }

    private func fetchIfNeeded(_ id: String) async {
        guard knownSongs[id] == nil else { return }
        do {
            let songs = try await fetchSongs([id])
            knownSongs[id] = songs.first { $0.id == id && $0.hasArtistMetadata }
        } catch {
            requestedIDs.remove(id)
            DebugLogger.log("Artist lookup failed for \(id): \(error)", category: .playback)
        }
    }
}
