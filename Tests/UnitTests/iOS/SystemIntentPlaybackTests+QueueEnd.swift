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
        try await withAirPlaySong { player, song in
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
        try await withAirPlaySong { player, song in
            let samples = try #require(player.airPlaySamples)
            try await waitUntil { player.isPlaying && samples.position > 5 }

            player.skipToNext()
            #expect(!player.isPlaybackRequested)
            #expect(!player.isPlaying)
            #expect(player.currentSong == song)

            // The renderer stops on its own queue, so let its last clock tick
            // arrive before comparing.
            try await Task.sleep(for: .milliseconds(200))
            let stoppedAt = samples.position
            try await Task.sleep(for: .milliseconds(500))
            #expect(samples.position == stoppedAt)
        }
    }

    /// Runs `body` with Autoplay off and the only song just started over
    /// AirPlay at 0:05.
    private func withAirPlaySong(_ body: (AudioPlayerManager, Song) async throws -> Void) async throws {
        let player = AudioPlayerManager.shared
        let previousAutoplay = player.autoplayEnabled
        let song = remoteSong()
        let source = try #require(song.audioURL)
        let file = AudioCacheStore.mainAudioURL(for: song.id, sourceURL: source)
        defer {
            reset(player)
            player.autoplayEnabled = previousAutoplay
            AudioCacheStore.removeSongCache(for: song.id)
        }
        try await prepare(player)
        try cacheSilence(for: song)
        player.autoplayEnabled = false
        player.currentSong = song
        player.currentPlaybackURL = file
        player.startAirPlaySamples(file, position: 5)
        try #require(player.isPlaybackRequested)
        try await body(player, song)
    }
}
