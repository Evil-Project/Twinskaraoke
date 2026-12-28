import AVFoundation
import Foundation
import Testing
@testable import Twinskaraoke

/// What the player does today when the headphones are unplugged or the media
/// server restarts: for a loading song, for the radio and, where the machine
/// can play sound, for a song that is playing.
extension SystemIntentPlaybackTests {
    enum Source: CaseIterable { case song, radio }

    // MARK: Audio output

    @Test("Losing the output pauses, and a new output doesn't start playback again", arguments: Source.allCases)
    func outputDisappears(source: Source) async throws {
        try await withPlayer { player, server in
            start(source, on: player, from: server)
            let playing = player.currentSong

            await changeRoute(.oldDeviceUnavailable)
            expectPaused(player)
            #expect(player.currentSong == playing)

            await changeRoute(.newDeviceAvailable)
            expectPaused(player)
        }
    }

    @Test("Other output changes don't interrupt playback", arguments: [
        AVAudioSession.RouteChangeReason.newDeviceAvailable, .categoryChange, .override, .routeConfigurationChange,
    ], Source.allCases)
    func outputChanges(reason: AVAudioSession.RouteChangeReason, source: Source) async throws {
        try await withPlayer { player, server in
            start(source, on: player, from: server)
            player.seek(to: 0.5)
            let (playing, position, connection) = (player.currentSong, player.playbackTime, player.radioPlayer)
            #expect(position == (source == .song ? 30 : 0))

            await changeRoute(reason)

            expectLoading(player)
            #expect(player.currentSong == playing)
            #expect(player.playbackTime == position)
            #expect(player.radioPlayer === connection)
        }
    }

    // MARK: Media server restart

    @Test("A media server restart pauses until Play, which carries on where it was", arguments: Source.allCases)
    func mediaServicesReset(source: Source) async throws {
        try await withPlayer { player, server in
            start(source, on: player, from: server)
            player.seek(to: 0.5)
            let (playing, position, queue) = (player.currentSong, player.playbackTime, player.queue)

            await restartMediaServer()

            expectPaused(player)
            #expect(player.loadedEngine == nil)
            #expect(player.radioPlayer == nil)
            #expect(!player.isRemotePlaybackCaching)
            #expect(player.currentSong == playing)
            #expect(player.queue == queue)

            player.togglePlayPause()
            try await waitForPlayback { player.isBuffering }
            expectLoading(player)
            #expect(player.isRadioMode == (source == .radio))
            #expect(player.playbackTime == position)
        }
    }

    @Test("A media server restart also stops a song on AirPlay and keeps its position")
    func mediaServicesResetOnAirPlay() async throws {
        try await withPlayer { player, _ in
            let song = try cachedSong(index: 0)
            defer { AudioCacheStore.removeSongCache(for: song.id) }
            let file = try #require(AudioCacheStore.playableMainURL(for: song.id))
            (player.currentSong, player.currentPlaybackURL) = (song, file)
            player.startAirPlaySamples(file, position: 5)
            expectLoading(player)

            await restartMediaServer()

            expectPaused(player)
            #expect(player.airPlaySamples == nil)
            #expect(player.currentSong == song)
            #expect(player.playbackTime == 5)
        }
    }

    // MARK: With sound

    @Test(
        "A playing song pauses at its position, and Play carries on from there",
        .enabled(if: audioOutputAvailable, "Needs an audio output device."), arguments: [false, true]
    )
    func playingSongIsStopped(byRestart: Bool) async throws {
        try await withPlayer { player, _ in
            let song = try cachedSong(index: 0)
            defer { AudioCacheStore.removeSongCache(for: song.id) }
            player.playInOrder(song: song, context: [song])
            try await waitForPlayback { player.loadedEngine?.hasPlayableMainMedia == true }
            player.seek(to: 0.5)
            try await waitForPlayback { player.playbackTime > 30.2 && player.lastKnownPlaybackTime > 30 }

            if byRestart { await restartMediaServer() } else { await changeRoute(.oldDeviceUnavailable) }
            expectPaused(player)
            #expect((player.loadedEngine == nil) == byRestart)
            let paused = player.playbackTime
            #expect((30 ..< 35).contains(paused))

            player.togglePlayPause()
            try await waitForPlayback { player.isPlaying && player.playbackTime > paused + 0.2 }
            #expect(player.playbackTime < paused + 5)
        }
    }

    func start(_ source: Source, on player: AudioPlayerManager, from server: StalledServer) {
        switch source {
        case .song:
            let songs = server.songs(2)
            player.playInOrder(song: songs[0], context: songs)
        case .radio: tuneIn(player, to: server)
        }
    }

    private func restartMediaServer() async {
        NotificationCenter.default.post(name: AVAudioSession.mediaServicesWereResetNotification, object: nil)
        await deliverMainQueue()
    }

    private func changeRoute(_ reason: AVAudioSession.RouteChangeReason) async {
        NotificationCenter.default.post(
            name: AVAudioSession.routeChangeNotification, object: AVAudioSession.sharedInstance(),
            userInfo: [AVAudioSessionRouteChangeReasonKey: reason.rawValue]
        )
        await deliverMainQueue()
    }

    /// The player receives these notifications through the main queue.
    func deliverMainQueue() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async { continuation.resume() }
        }
    }
}
