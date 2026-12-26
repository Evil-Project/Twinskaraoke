import Foundation
import Testing
@testable import Twinskaraoke

@Suite("Missing artist lookup")
@MainActor
struct SongMetadataEnricherTests {
    /// Stands in for the player: what is playing, and what the lookup returns.
    @MainActor
    private final class Player {
        var currentSong: Song?
        var response: Result<[Song], any Error> = .success([])
        var whileFetching: () -> Void = {}
        private(set) var requestedIDs: [[String]] = []

        func fetch(_ ids: [String]) throws -> [Song] {
            requestedIDs.append(ids)
            whileFetching()
            return try response.get()
        }

        func play(_ song: Song, using enricher: SongMetadataEnricher) async {
            // Same order as AudioPlayerManager: the lookup starts just before
            // the song becomes the current one.
            let lookup = enricher.enrich(song, currentSong: { self.currentSong }, apply: { self.currentSong = $0 })
            currentSong = song
            await lookup?.value
        }
    }

    private let player = Player()
    private let enricher: SongMetadataEnricher

    init() {
        let player = player
        enricher = SongMetadataEnricher { try player.fetch($0) }
    }

    private func song(_ id: String, artists: [String] = [], path: String? = nil, oss: String? = nil) -> Song {
        Song(
            id: id,
            title: "Same Title",
            duration: 210,
            absolutePath: path,
            cloudflareID: nil,
            coverArt: nil,
            originalArtists: artists,
            coverArtists: [],
            userUploaded: nil,
            oss: oss
        )
    }

    @Test("A song without an artist is looked up by its ID and keeps its own audio path")
    func fillsArtist() async {
        player.response = .success([song("a", artists: ["Artist"], path: "audio/other.mp3")])

        await player.play(song("a", path: "audio/own.mp3"), using: enricher)

        #expect(player.requestedIDs == [["a"]])
        #expect(player.currentSong?.originalArtists == ["Artist"])
        #expect(player.currentSong?.absolutePath == "audio/own.mp3")
    }

    @Test("A song with only the fallback audio address keeps playing from it")
    func keepsFallbackAudioAddress() async throws {
        let restored = song("a", oss: "https://example.com/fallback.mp3")
        let source = try #require(restored.audioURL)
        player.response = .success([song("a", artists: ["Artist"], path: "audio/other.mp3")])

        await player.play(restored, using: enricher)

        #expect(player.currentSong?.originalArtists == ["Artist"])
        #expect(player.currentSong?.audioURL == source)
    }

    @Test("A song without an audio address gets the one from the lookup")
    func fillsMissingAudioAddress() async throws {
        let found = song("a", artists: ["Artist"], path: "audio/found.mp3")
        let source = try #require(found.audioURL)
        player.response = .success([found])

        await player.play(song("a"), using: enricher)

        #expect(player.currentSong?.audioURL == source)
    }

    @Test("A song that has an artist isn't looked up")
    func skipsCompleteSong() async {
        await player.play(song("a", artists: ["Artist"]), using: enricher)

        #expect(player.requestedIDs.isEmpty)
    }

    @Test("Another song with the same title is ignored")
    func ignoresOtherSong() async {
        player.response = .success([song("b", artists: ["Someone Else"])])

        await player.play(song("a"), using: enricher)

        #expect(player.currentSong?.id == "a")
        #expect(player.currentSong?.hasArtistMetadata == false)
    }

    @Test("A result that arrives after a skip leaves the new song alone and is used on the next play")
    func skipDuringLookup() async {
        player.response = .success([song("a", artists: ["Artist"])])
        player.whileFetching = { player.currentSong = song("b", artists: ["Other"]) }

        await player.play(song("a"), using: enricher)
        #expect(player.currentSong?.id == "b")
        #expect(player.currentSong?.originalArtists == ["Other"])

        player.whileFetching = {}
        await player.play(song("a"), using: enricher)
        #expect(player.currentSong?.originalArtists == ["Artist"])
        #expect(player.requestedIDs.count == 1)
    }

    @Test("A failed lookup is tried again the next time the song plays")
    func retriesAfterFailure() async {
        player.response = .failure(URLError(.notConnectedToInternet))
        await player.play(song("a"), using: enricher)
        #expect(player.currentSong?.hasArtistMetadata == false)

        player.response = .success([song("a", artists: ["Artist"])])
        await player.play(song("a"), using: enricher)
        #expect(player.currentSong?.originalArtists == ["Artist"])
    }

    @Test("Replaying the song shows the artist again without another request")
    func replayUsesKnownResult() async {
        player.response = .success([song("a", artists: ["Artist"])])
        await player.play(song("a"), using: enricher)

        // The queue still holds the copy without an artist.
        await player.play(song("a"), using: enricher)

        #expect(player.currentSong?.originalArtists == ["Artist"])
        #expect(player.requestedIDs.count == 1)
    }

    @Test("A song the server has no artist for is asked about only once")
    func unknownArtistAskedOnce() async {
        await player.play(song("a"), using: enricher)
        await player.play(song("a"), using: enricher)

        #expect(player.requestedIDs.count == 1)
    }
}
