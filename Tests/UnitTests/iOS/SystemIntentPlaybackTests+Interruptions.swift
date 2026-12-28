import AVFoundation
import Foundation
import Testing
@testable import Twinskaraoke

/// What the player does today when a call, Siri or another app interrupts it.
/// The tests call what the system's notifications lead to: on iOS 27 those
/// carry objects that only the system can create.
extension SystemIntentPlaybackTests {
    @Test("An interruption pauses, and playback carries on when the system says so", arguments: Source.allCases)
    func interruption(source: Source) async throws {
        try await withPlayer { player, server in
            start(source, on: player, from: server)
            player.seek(to: 0.5)
            let (playing, position) = (player.currentSong, player.playbackTime)

            player.audioSessionInterruptionBegan()
            expectPaused(player)
            #expect(player.currentSong == playing)
            #expect(player.playbackTime == position)

            player.audioSessionInterruptionEnded(shouldResume: true)
            try await waitForPlayback { player.isBuffering }
            expectLoading(player)
            #expect(player.currentSong == playing)
            #expect(player.playbackTime == position)
        }
    }

    @Test("Without the system's go-ahead, playback stays paused", arguments: Source.allCases)
    func interruptionWithoutResume(source: Source) async throws {
        try await withPlayer { player, server in
            start(source, on: player, from: server)
            player.audioSessionInterruptionBegan()
            player.audioSessionInterruptionEnded(shouldResume: false)
            try await expectStaysPaused(player)

            // That interruption is over, so a later go-ahead isn't for it.
            player.audioSessionInterruptionEnded(shouldResume: true)
            try await expectStaysPaused(player)
        }
    }

    @Test("What was paused before the interruption stays paused after it")
    func interruptionWhilePaused() async throws {
        try await withPlayer { player, server in
            start(.song, on: player, from: server)
            player.togglePlayPause()

            player.audioSessionInterruptionBegan()
            player.audioSessionInterruptionEnded(shouldResume: true)

            try await expectStaysPaused(player)
        }
    }

    @Test("Pausing during the interruption keeps it paused afterwards")
    func pauseDuringInterruption() async throws {
        try await withPlayer { player, server in
            start(.song, on: player, from: server)
            player.audioSessionInterruptionBegan()
            player.pauseCurrentPlayback()

            player.audioSessionInterruptionEnded(shouldResume: true)

            try await expectStaysPaused(player)
        }
    }

    @Test("A second interruption before the first one ends doesn't lose the wish to resume")
    func overlappingInterruptions() async throws {
        try await withPlayer { player, server in
            start(.song, on: player, from: server)
            player.audioSessionInterruptionBegan()
            player.audioSessionInterruptionBegan()

            player.audioSessionInterruptionEnded(shouldResume: true)

            try await waitForPlayback { player.isBuffering }
            expectLoading(player)
        }
    }

    /// iOS 26 posts one notification for both ends, which a test can post, too.
    @Test("The interruption notification of iOS 26 pauses and resumes", .enabled(if: usesLegacyInterruptions, "iOS 27 uses other notifications."))
    func legacyNotification() async throws {
        try await withPlayer { player, server in
            func post(_ info: [String: UInt]) async {
                NotificationCenter.default.post(
                    name: AVAudioSession.interruptionNotification, object: AVAudioSession.sharedInstance(), userInfo: info
                )
                await deliverMainQueue()
            }
            start(.song, on: player, from: server)

            await post([AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.began.rawValue])
            expectPaused(player)

            await post([
                AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.ended.rawValue,
                AVAudioSessionInterruptionOptionKey: AVAudioSession.InterruptionOptions.shouldResume.rawValue,
            ])
            try await waitForPlayback { player.isBuffering }
            expectLoading(player)
        }
    }

    @Test(
        "A playing song carries on at its position after an interruption",
        .enabled(if: audioOutputAvailable, "Needs an audio output device.")
    )
    func interruptedPlayingSong() async throws {
        try await withPlayer { player, _ in
            let song = try cachedSong(index: 0)
            defer { AudioCacheStore.removeSongCache(for: song.id) }
            player.playInOrder(song: song, context: [song])
            try await waitForPlayback { player.loadedEngine?.hasPlayableMainMedia == true }
            player.seek(to: 0.5)
            try await waitForPlayback { player.playbackTime > 30.2 }

            player.audioSessionInterruptionBegan()
            expectPaused(player)
            let paused = player.playbackTime
            #expect((30.2 ..< 35).contains(paused))

            player.audioSessionInterruptionEnded(shouldResume: true)
            try await waitForPlayback { player.isPlaying && player.playbackTime > paused + 0.2 }
            #expect(player.playbackTime < paused + 5)
        }
    }

    /// Resuming waits for the audio session, which the interruption has
    /// deactivated. So this activates it, which also starts what waits for it.
    private func expectStaysPaused(
        _ player: AudioPlayerManager, sourceLocation: SourceLocation = #_sourceLocation
    ) async throws {
        expectPaused(player, sourceLocation: sourceLocation)
        player.audioSessionController.prepareForPlayback()
        try await waitForPlayback {
            player.audioSessionController.performWhenReady({}, replacingPending: false)
        }
        await deliverMainQueue()
        expectPaused(player, sourceLocation: sourceLocation)
    }
}

/// Which notifications the player observes, decided as in
/// `observeAudioSessionInterruptions`.
private nonisolated let usesLegacyInterruptions: Bool = {
    #if compiler(>=6.4)
    if #available(iOS 27.0, *) { return false }
    #endif
    return true
}()
