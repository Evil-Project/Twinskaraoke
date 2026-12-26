import AVFoundation
import Foundation
import Testing
@testable import Twinskaraoke

/// Moving the slider while nothing is loaded. These belong to the serialized
/// suite because they use the shared player, which the other tests play on.
///
/// The songs point at a host that doesn't exist, and each test stops the
/// player before its download task gets to run, so nothing is requested.
extension SystemIntentPlaybackTests {
    @Test("A seek after a failed load replaces the position the load should have started at")
    func seekAfterFailedLoadIsKept() async throws {
        let player = AudioPlayerManager.shared
        let song = remoteSong()
        defer { reset(player) }
        try await prepare(player)

        // What a load that failed while resuming at 0:10 leaves behind.
        player.currentSong = song
        player.lastKnownPlaybackTime = 10
        player.setPreferredStreamResumeTime(10, for: song.id)

        try await expectSeekIsKept(by: player, song: song)
    }

    @Test("A seek after pausing a song while it loads is kept")
    func seekAfterPausingALoadingSongIsKept() async throws {
        let player = AudioPlayerManager.shared
        let song = remoteSong()
        defer {
            reset(player)
            AudioCacheStore.removeSongCache(for: song.id)
        }
        try await prepare(player)
        player.currentSong = song
        player.lastKnownPlaybackTime = 10

        // Play, then Pause before the file is there. The file is put in place
        // before the loading task runs, so it finds it instead of downloading.
        player.togglePlayPause()
        try #require(player.isRemotePlaybackCaching)
        player.togglePlayPause()
        try cacheSilence(for: song)
        try await waitUntil { !player.isRemotePlaybackCaching }
        try #require(player.loadFailure == nil)
        #expect(!player.isPlaying)
        // Without the file, Play goes through the loading path again, which
        // reports the position it will start at right away.
        AudioCacheStore.removeSongCache(for: song.id)

        try await expectSeekIsKept(by: player, song: song)
    }

    @Test("A seek after taking playback back from the watch is kept")
    func seekAfterWatchHandoverIsKept() async throws {
        let player = AudioPlayerManager.shared
        let song = remoteSong()
        defer { reset(player) }
        try await prepare(player)

        player.finishWatchTransfer(CompanionPlayback.Snapshot(
            sessionID: UUID(), revision: 1, owner: .watch, song: song, queue: [song], isPlaying: false,
            isRadio: false, position: 10, duration: Double(song.duration), isShuffled: false,
            repeatSetting: .off, updatedAt: .now
        ))
        #expect(player.playbackTime == 10)

        try await expectSeekIsKept(by: player, song: song)
    }

    /// Moves the slider to 0:30 of a one-minute song, then checks the position
    /// the app shows, the one it saves for the next launch and the one Play
    /// starts at.
    private func expectSeekIsKept(by player: AudioPlayerManager, song: Song) async throws {
        player.seek(to: 0.5)
        #expect(player.playbackTime == 30)
        #expect(await savedPosition(of: song, expecting: 30) == 30)

        player.togglePlayPause()
        #expect(player.isBuffering)
        #expect(player.playbackTime == 30)
    }

    /// The saved position, once it is the expected one or two seconds passed.
    private func savedPosition(of song: Song, expecting expected: TimeInterval) async -> TimeInterval? {
        let deadline = ContinuousClock.now + .seconds(2)
        while true {
            let saved = await PlaybackSessionStore.load()
            let position = saved?.song.id == song.id ? saved?.position : nil
            if position == expected || ContinuousClock.now >= deadline { return position }
            try? await Task.sleep(for: .milliseconds(20))
        }
    }

    /// Leaves the player empty, with the audio session active so that Play
    /// starts loading at once instead of waiting for the activation.
    private func prepare(_ player: AudioPlayerManager) async throws {
        reset(player)
        try await waitUntil { player.audioSessionController.performWhenReady({}, replacingPending: true) }
    }

    private func reset(_ player: AudioPlayerManager) {
        player.pauseIfPlaying()
        player.stopStreamPlayer()
        player.loadedEngine?.stop()
        player.setPlaybackState(playing: false, buffering: false, reason: "test")
        player.clearPreferredStreamResumeTime()
        player.lastKnownPlaybackTime = 0
        player.currentSong = nil
        player.currentPlaybackURL = nil
    }

    private func waitUntil(_ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(8)
        while !condition(), ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(15))
        }
        try #require(condition())
    }

    private func remoteSong() -> Song {
        let id = "seek-test-\(UUID().uuidString)"
        return Song(
            id: id, title: "Seek Test", duration: 60, absolutePath: "https://example.invalid/\(id).wav",
            cloudflareID: nil, coverArt: nil, originalArtists: ["Simulator"], coverArtists: ["Simulator"],
            userUploaded: nil
        )
    }

    private func cacheSilence(for song: Song) throws {
        let source = try #require(song.audioURL)
        _ = AudioCacheStore.ensureSongDirectory(for: song.id)
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 8000, channels: 1))
        let file = try AVAudioFile(
            forWriting: AudioCacheStore.mainAudioURL(for: song.id, sourceURL: source), settings: format.settings
        )
        let second = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 8000))
        second.frameLength = 8000
        for _ in 0 ..< song.duration { try file.write(from: second) }
        AudioCacheStore.writeMainSourceURL(source, for: song.id)
    }
}
