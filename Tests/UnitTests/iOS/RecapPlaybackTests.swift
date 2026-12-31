import Foundation
import Testing
@testable import Twinskaraoke

@MainActor
@Suite("Recap playback")
struct RecapPlaybackTests {
    private let start = Date(timeIntervalSince1970: 1000)

    private func model() throws -> RecapPlaybackModel {
        try RecapPlaybackModel(story: RecapStory(recap: RecapFixtures.recap()))
    }

    @Test("Slides can't move before the start or past either end")
    func bounds() throws {
        let model = try model()
        model.next(at: start)
        #expect(model.index == 0 && !model.hasStarted)
        model.start(at: start)
        model.previous(at: start)
        #expect(model.slide == .intro)
        for _ in 0 ..< 20 { model.next(at: start) }
        #expect(model.slide == .share && model.isLast)
        model.replay(at: start)
        #expect(model.slide == .intro)
    }

    @Test("Only the slide after the intro fades in over it")
    func introHandover() throws {
        let model = try model()
        model.start(at: start)
        model.next(at: start)
        #expect(model.slide == .minutes && model.arrivedFromIntro)
        model.next(at: start)
        #expect(!model.arrivedFromIntro)
        model.previous(at: start)
        #expect(model.slide == .minutes && !model.arrivedFromIntro)
    }

    @Test("Pausing and leaving the app both hold the bar where it is")
    func progress() throws {
        let model = try model()
        model.start(at: start)
        model.next(at: start)
        #expect(model.progress(at: start + 3.5) == 0.5)
        model.togglePause(at: start + 3.5)
        #expect(model.progress(at: start + 60) == 0.5)
        model.setActive(false, at: start + 60)
        model.togglePause(at: start + 61)
        #expect(model.progress(at: start + 90) == 0.5)
        model.setActive(true, at: start + 90)
        #expect(model.progress(at: start + 93.5) == 1)
    }

    @Test("The music goes round its tracks and pauses the app's own")
    func music() throws {
        var pauses = 0
        let tracks = try ["a", "b"].map { try #require(URL(string: "file:///missing/\($0).mp3")) }
        let player = RecapMusicPlayer(tracks: tracks, notificationCenter: NotificationCenter(), pauseAppPlayback: { pauses += 1 })
        player.start()
        #expect(pauses == 1 && player.trackIndex == 0)
        player.trackEnded()
        #expect(player.trackIndex == 1)
        player.trackEnded()
        #expect(player.trackIndex == 0)
        player.toggleMuted()
        let before = pauses
        player.trackEnded()
        #expect(player.isMuted && pauses == before)
    }

    @Test("Coming back to the app doesn't take over from the listener's own music")
    func takeover() async throws {
        var pauses = 0
        let center = NotificationCenter()
        let track = try #require(URL(string: "file:///missing/a.mp3"))
        let player = RecapMusicPlayer(tracks: [track, track], notificationCenter: center, pauseAppPlayback: { pauses += 1 })
        player.resume()
        #expect(pauses == 0, "Nothing to carry on with before Play")
        player.start()
        player.suspend()
        player.resume()
        #expect(pauses == 2)
        player.suspend()
        #expect(player.isSuspended)
        center.post(name: MediaPlaybackCoordinator.audioWillPlay, object: nil)
        // The observer hops to the main actor in a task.
        #expect(await eventually { !player.isSuspended })
        player.resume()
        #expect(pauses == 2)
    }

    private func eventually(_ condition: () -> Bool) async -> Bool {
        for _ in 0 ..< 1000 where !condition() { await Task.yield() }
        return condition()
    }

    @Test("Muting before Play is only a choice; it never stops the app's music")
    func muteBeforeStart() throws {
        var pauses = 0
        let track = try #require(URL(string: "file:///missing/a.mp3"))
        let player = RecapMusicPlayer(tracks: [track], notificationCenter: NotificationCenter(), pauseAppPlayback: { pauses += 1 })
        player.toggleMuted()
        player.toggleMuted()
        #expect(!player.isMuted && pauses == 0)
        player.toggleMuted()
        player.start()
        #expect(player.isMuted && pauses == 0)
        player.toggleMuted()
        #expect(pauses == 1)
    }

    @Test("Buttons on the card stay 44 points on a small screen", arguments: [375.0, 393, 430, 1024])
    func targets(width: Double) {
        let size = CGSize(width: width, height: 852)
        #expect(RecapCard.minimumTarget(in: size) * RecapCard.scale(in: size) >= 43.99)
    }

    @Test("Without any track there is no music to turn on")
    func silence() {
        let player = RecapMusicPlayer(tracks: [], notificationCenter: NotificationCenter(), pauseAppPlayback: {})
        player.start()
        #expect(!player.hasTracks)
    }
}
