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

    @Test("Without any track there is no music to turn on")
    func silence() {
        let player = RecapMusicPlayer(tracks: [], notificationCenter: NotificationCenter(), pauseAppPlayback: {})
        player.start()
        #expect(!player.hasTracks)
    }
}
