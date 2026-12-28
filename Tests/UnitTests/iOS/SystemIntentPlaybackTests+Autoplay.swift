import Foundation
import Testing
@testable import Twinskaraoke

/// Next on the last song makes Autoplay look for more while the song goes on.
/// These belong to the serialized suite because they use the shared player.
///
/// Each test takes the search back before its task gets to run, so nothing is
/// requested.
extension SystemIntentPlaybackTests {
    enum LastSong: CaseIterable {
        case loading, airPlay, localFile
    }

    @Test("Turning Autoplay off while it looks for songs leaves the last song going", arguments: LastSong.allCases)
    func songGoesOnAfterAutoplayIsTurnedOff(_ kind: LastSong) async throws {
        try await withLastSong { player, song, file in
            switch kind {
            case .loading: player.togglePlayPause()
            case .airPlay: player.startAirPlaySamples(file, position: 5)
            case .localFile: player.startPlayingFile(file)
            }
            let wasPlaying = player.isPlaying
            try #require(player.isPlaybackRequested)
            try #require(wasPlaying || player.isBuffering)

            player.skipToNext()
            player.autoplayEnabled = false
            #expect(player.isPlaying == wasPlaying)
            #expect(player.isBuffering == !wasPlaying)
            #expect(player.isPlaybackRequested)
            #expect(player.currentSong == song)
        }
    }

    @Test("Turning Autoplay off after the last song ended shows the player as stopped", arguments: [false, true])
    func playerStopsAfterAutoplayIsTurnedOff(onAirPlay: Bool) async throws {
        try await withLastSong { player, _, file in
            if onAirPlay {
                player.startAirPlaySamples(file, position: 5)
                player.streamPlaybackRequested = false
            } else {
                await open(file, in: player.avEngine)
                player.avEngine.finishOutgoingDeckForTesting()
                try #require(player.avEngine.currentURL == file)
            }
            // Until Autoplay has found a song, the ended one counts as playing.
            player.setPlaybackState(playing: true, buffering: false)
            player.playNextOrRandom()
            try #require(player.isPlaying)

            player.autoplayEnabled = false
            #expect(!player.isPlaying)
            #expect(!player.isPlaybackRequested)
        }
    }

    @Test("Pause reaches a song that is still opening while Autoplay looks for more")
    func pauseWhileTheFileOpens() async throws {
        try await withLastSong { player, _, file in
            player.startPlayingFile(file, startAt: 5)
            player.skipToNext()

            player.togglePlayPause()
            #expect(!player.isPlaying)
            #expect(player.lastKnownPlaybackTime == 5)

            // Another engine that opens the file afterwards tells when the
            // first one would have been done.
            let other = AVEnginePlayback()
            defer { other.stop() }
            await open(file, in: other)
            #expect(player.loadedEngine?.currentURL == nil)
            #expect(player.loadedEngine?.isPlaying == false)
        }
    }

    @Test(
        "Pause stops the last song while Autoplay looks for more, and Play carries on",
        .enabled(if: audioOutputAvailable, "Needs an audio output device.")
    )
    func pauseWhileAutoplayLooksForSongs() async throws {
        try await withLastSong { player, song, file in
            player.startPlayingFile(file, startAt: 5)
            let engine = try #require(player.loadedEngine)
            try await waitUntil { player.isPlaying && engine.isPlaying }
            player.skipToNext()
            try #require(engine.isPlaying)

            player.togglePlayPause()
            #expect(!engine.isPlaying)
            #expect(!engine.isEngineRunning)
            #expect(!player.isPlaying)
            #expect(player.playbackTime >= 5)

            player.togglePlayPause()
            #expect(engine.isPlaying)
            #expect(player.isPlaying)
            #expect(player.currentSong == song)
        }
    }

    @Test("Choosing a song without audio shows the player as stopped", arguments: [false, true])
    func songWithoutAudioStops(whileAutoplayLooksForSongs: Bool) async throws {
        try await withLastSong { player, _, file in
            let reporter = player.playCountReporter
            let (send, readToken) = (reporter.send, reporter.readToken)
            defer { (reporter.send, reporter.readToken) = (send, readToken) }
            reporter.send = { _ in }
            reporter.readToken = { nil }
            let silent = Song(
                id: "no-audio-\(UUID().uuidString)", title: "No Audio", duration: 60, absolutePath: nil,
                cloudflareID: nil, coverArt: nil, originalArtists: ["Simulator"], coverArtists: ["Simulator"],
                userUploaded: nil
            )
            player.startPlayingFile(file)
            if whileAutoplayLooksForSongs { player.skipToNext() }

            player.playInOrder(song: silent, context: [silent])
            #expect(player.currentSong == silent)
            #expect(!player.isPlaying)
            #expect(!player.isPlaybackRequested)
        }
    }

    @Test("With AI stems, a song has ended once its instrumental has")
    func instrumentalEndsTheSong() async throws {
        try await withLastSong { _, _, file in
            let engine = AVEnginePlayback()
            defer { engine.stop() }
            await withCheckedContinuation { opened in
                engine.playStems(originalURL: file, vocalsURL: file, instrumentsURL: file, startOffset: 0) {
                    opened.resume()
                }
            }
            try #require(engine.mode == .aiStems)

            engine.finishOutgoingDeckForTesting()
            #expect(engine.hasUnfinishedMedia)
            let instrumental = engine.stemInstrumental
            instrumental.deliverCompletionForTesting(scheduledGeneration: instrumental.scheduleGenerationForTesting)
            #expect(!engine.hasUnfinishedMedia)
        }
    }

    private func open(_ file: URL, in engine: AVEnginePlayback) async {
        await withCheckedContinuation { opened in
            engine.play(url: file, onReady: { opened.resume() })
        }
    }

    /// Runs `body` with Autoplay on and an otherwise empty player on the only
    /// song. `file` is a copy of its audio outside the cache, so Play loads it.
    private func withLastSong(_ body: (AudioPlayerManager, Song, URL) async throws -> Void) async throws {
        let player = AudioPlayerManager.shared
        let previous = (player.autoplayEnabled, player.aiEnabled, player.repeatMode)
        let song = remoteSong()
        let source = try #require(song.audioURL)
        let file = FileManager.default.temporaryDirectory.appending(path: "\(song.id).wav")
        defer {
            reset(player)
            (player.autoplayEnabled, player.aiEnabled, player.repeatMode) = previous
            AudioCacheStore.removeSongCache(for: song.id)
            try? FileManager.default.removeItem(at: file)
        }
        try await prepare(player)
        try cacheSilence(for: song)
        try FileManager.default.moveItem(at: AudioCacheStore.mainAudioURL(for: song.id, sourceURL: source), to: file)
        (player.autoplayEnabled, player.aiEnabled, player.repeatMode) = (true, false, .off)
        player.currentSong = song
        player.currentPlaybackURL = file
        try await body(player, song, file)
    }
}
