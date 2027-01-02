import Foundation
import Testing
@testable import Twinskaraoke

@MainActor
@Suite("Recap playback")
struct RecapPlaybackTests {
    private let start = Date(timeIntervalSince1970: 1000)

    private func model() throws -> RecapPlaybackModel<RecapSlide> {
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

    /// What the listener does just as a slide's time runs out, before the
    /// timer gets to go on.
    enum LastMoment: CaseIterable { case nothing, pauses, taps, leaves }

    @Test("A slide that runs out goes on once, unless the listener was faster", arguments: LastMoment.allCases)
    func timer(moment: LastMoment) async throws {
        var act: () -> Void = {}
        var waited: TimeInterval?
        let model = try RecapPlaybackModel(story: RecapStory(recap: RecapFixtures.recap()), sleep: { seconds in
            waited = seconds
            act()
            if moment == .leaves { throw CancellationError() }
        })
        model.start()
        model.next()
        act = {
            switch moment {
            case .nothing, .leaves: break
            case .pauses: model.togglePause()
            case .taps: model.next()
            }
        }
        await model.waitForNextSlide()
        #expect(try (6.0 ... 7).contains(#require(waited)))
        #expect(model.index == (moment == .nothing || moment == .taps ? 2 : 1))
        #expect(model.isPaused == (moment == .pauses))
    }

    @Test("Nothing waits before the start, while paused or on the last slide")
    func timerAtRest() async throws {
        var waits = 0
        let model = try RecapPlaybackModel(story: RecapStory(recap: RecapFixtures.recap()), sleep: { _ in waits += 1 })
        await model.waitForNextSlide()
        model.start()
        model.togglePause()
        await model.waitForNextSlide()
        for _ in 0 ..< 20 { model.next() }
        await model.waitForNextSlide()
        #expect(waits == 0 && model.isLast)
    }

    @Test("A track that can't play is skipped, until none is left")
    func failures() throws {
        let tracks = try ["a", "b", "c"].map { try #require(URL(string: "file:///missing/\($0).mp3")) }
        let player = RecapMusicPlayer(tracks: tracks, notificationCenter: NotificationCenter(), pauseAppPlayback: {})
        player.start()
        player.trackFailed()
        #expect(player.trackIndex == 1 && player.isRunning)
        player.trackEnded()
        player.trackFailed()
        player.trackFailed()
        #expect(player.trackIndex == 1 && player.isRunning, "A track that played starts the count over")
        player.trackFailed()
        #expect(!player.isRunning)
    }

    @Test("After every track failed, starting again loads and tries them all afresh")
    func failedTracksReload() async throws {
        var pauses = 0
        let folder = FileManager.default.temporaryDirectory
        let tracks = ["a", "b"].map { folder.appending(path: "missing-\($0)-\(UUID().uuidString).mp3") }
        let player = RecapMusicPlayer(tracks: tracks, notificationCenter: NotificationCenter(), pauseAppPlayback: { pauses += 1 })
        player.start()
        #expect(await eventually { !player.isRunning })
        #expect(pauses == 2 && player.trackIndex == 1)

        player.start()
        #expect(player.isRunning)
        #expect(await eventually { !player.isRunning })
        #expect(pauses == 4 && player.trackIndex == 0, "Both tracks were tried again")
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

    /// Waits up to five seconds for `condition`, checking every 10 ms.
    private func eventually(_ condition: () -> Bool) async -> Bool {
        let deadline = ContinuousClock.now + .seconds(5)
        while !condition() {
            guard ContinuousClock.now < deadline else { return false }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return true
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
