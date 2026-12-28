import Foundation
import Testing
@testable import Twinskaraoke

/// Next on the last song with Autoplay off stops playback, also when that song
/// isn't playing through the engine. These belong to the serialized suite
/// because they use the shared player.
extension SystemIntentPlaybackTests {
    @Test("Next on the last song stops it while it loads, and Play starts it after all")
    func nextStopsALoadingSong() async throws {
        let player = AudioPlayerManager.shared
        let previousAutoplay = player.autoplayEnabled
        let song = remoteSong()
        defer {
            reset(player)
            player.autoplayEnabled = previousAutoplay
            AudioCacheStore.removeSongCache(for: song.id)
        }
        try await prepare(player)
        player.autoplayEnabled = false
        player.currentSong = song
        player.togglePlayPause()
        try #require(player.isRemotePlaybackCaching)

        player.skipToNext()
        #expect(!player.isBuffering)
        #expect(!player.isPlaybackRequested)

        // The file is there before the loading task looks for it, so the load
        // finishes without a download.
        try cacheSilence(for: song)
        try await waitUntil { !player.isRemotePlaybackCaching }
        try #require(player.loadFailure == nil)
        #expect(!player.isPlaying)
        #expect(player.currentSong == song)

        // Without the file, Play goes through the loading path again.
        AudioCacheStore.removeSongCache(for: song.id)
        player.togglePlayPause()
        #expect(player.isBuffering)
        #expect(player.isPlaybackRequested)
    }

    @Test("Next on the last song stops it while AirPlay starts")
    func nextStopsAStartingAirPlaySong() async throws {
        try await withCachedSong { player, song, file in
            player.startAirPlaySamples(file, position: 5)
            try #require(player.isPlaybackRequested)

            player.skipToNext()
            #expect(!player.isPlaybackRequested)
            #expect(!player.isPlaying)
            #expect(player.currentSong == song)
        }
    }

    @Test(
        "Next on the last song stops it while it plays over AirPlay",
        .enabled(if: audioOutputAvailable, "Needs an audio output device.")
    )
    func nextStopsAPlayingAirPlaySong() async throws {
        try await withCachedSong { player, song, file in
            player.startAirPlaySamples(file, position: 5)
            let samples = try #require(player.airPlaySamples)
            try await waitUntil { player.isPlaying && samples.position > 5 }

            player.skipToNext()
            #expect(!player.isPlaybackRequested)
            #expect(!player.isPlaying)
            #expect(player.currentSong == song)

            // The renderer pauses on its own queue, so the position may still
            // move a little. While it plays, it moves 20 times a second.
            var position = samples.position
            var unchangedSince = ContinuousClock.now
            try await waitUntil {
                if samples.position != position {
                    position = samples.position
                    unchangedSince = .now
                }
                return ContinuousClock.now - unchangedSince >= .milliseconds(500)
            }
        }
    }

    @Test(
        "Next stops the last song after Autoplay was turned off while it looked for songs",
        .enabled(if: audioOutputAvailable, "Needs an audio output device.")
    )
    func nextStopsAfterAutoplayIsTurnedOff() async throws {
        try await withCachedSong { player, song, file in
            player.autoplayEnabled = true
            player.startPlayingFile(file)
            let engine = try #require(player.loadedEngine)
            try await waitUntil { player.isPlaying && engine.isPlaying }

            // The request is taken back before its task runs, so nothing is
            // sent. The song plays on.
            player.skipToNext()
            player.autoplayEnabled = false
            try #require(engine.isPlaying)

            player.skipToNext()
            #expect(!engine.isPlaying)
            #expect(!engine.isEngineRunning)
            #expect(!player.isPlaybackRequested)
            #expect(player.currentSong == song)
        }
    }

    /// Runs `body` with Autoplay off and an otherwise empty player on a song
    /// whose file is cached.
    private func withCachedSong(_ body: (AudioPlayerManager, Song, URL) async throws -> Void) async throws {
        let player = AudioPlayerManager.shared
        let previous = (player.autoplayEnabled, player.aiEnabled)
        let song = remoteSong()
        let source = try #require(song.audioURL)
        let file = AudioCacheStore.mainAudioURL(for: song.id, sourceURL: source)
        defer {
            reset(player)
            (player.autoplayEnabled, player.aiEnabled) = previous
            AudioCacheStore.removeSongCache(for: song.id)
        }
        try await prepare(player)
        try cacheSilence(for: song)
        (player.autoplayEnabled, player.aiEnabled) = (false, false)
        player.currentSong = song
        player.currentPlaybackURL = file
        try await body(player, song, file)
    }
}
