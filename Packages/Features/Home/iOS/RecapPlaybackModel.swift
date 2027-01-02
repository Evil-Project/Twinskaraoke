import Foundation
import Observation

/// Where the recap story is: which slide, how far through it, and whether it
/// is paused.
@MainActor
@Observable
final class RecapPlaybackModel<Slide: Equatable & Sendable> {
    /// How long a slide stays.
    struct Timing {
        /// How long its bar takes to fill.
        let duration: TimeInterval
        /// False when something on the slide, such as a video, decides when it
        /// is over.
        var endsByItself = true
    }

    let slides: [Slide]
    private(set) var hasStarted = false
    private(set) var index = 0
    private(set) var isPaused = false
    /// The intro stays underneath until the slide after it has faded in.
    private(set) var arrivedFromIntro = false
    /// Changes whenever a slide opens, also when it is the same one again.
    private(set) var visit = 0

    @ObservationIgnored private var clock = ActiveAnimationClock()
    /// The app is in front and the story may move by itself.
    @ObservationIgnored private var isActive = true
    @ObservationIgnored private let timing: @MainActor (Slide) -> Timing
    @ObservationIgnored private let sleep: @MainActor (TimeInterval) async throws -> Void

    /// `sleep` waits out a slide; tests replace it.
    init(
        slides: [Slide],
        timing: @escaping @MainActor (Slide) -> Timing,
        sleep: @escaping @MainActor (TimeInterval) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }
    ) {
        self.slides = slides
        self.timing = timing
        self.sleep = sleep
    }

    var slide: Slide { slides[index] }
    var isLast: Bool { index == slides.count - 1 }

    /// How full the current slide's bar is, 0 to 1.
    func progress(at date: Date) -> Double {
        min(1, clock.elapsed(at: date) / timing(slide).duration)
    }

    func start(at date: Date = .now) {
        guard !hasStarted else { return }
        hasStarted = true
        open(0, at: date)
    }

    func next(at date: Date = .now) {
        guard hasStarted, !isLast else { return }
        open(index + 1, at: date)
    }

    func previous(at date: Date = .now) {
        guard hasStarted else { return }
        open(max(0, index - 1), at: date)
    }

    func replay(at date: Date = .now) {
        guard hasStarted else { return }
        open(0, at: date)
    }

    func togglePause(at date: Date = .now) {
        isPaused.toggle()
        updateClock(at: date)
    }

    func setActive(_ active: Bool, at date: Date = .now) {
        isActive = active
        updateClock(at: date)
    }

    /// Waits out the rest of the current slide, then opens the next one.
    /// The view runs it while the app is in front, and cancels and starts it
    /// again when anything above changes.
    func waitForNextSlide() async {
        let timing = timing(slide)
        guard hasStarted, !isLast, !isPaused, timing.endsByItself else { return }
        let waitingVisit = visit
        let remaining = timing.duration - clock.elapsed(at: .now)
        do { try await sleep(max(0, remaining)) } catch { return }
        // A tap can open the next slide or pause after the sleep ended but
        // before this runs; going on would skip a slide or undo the pause.
        guard !Task.isCancelled, !isPaused, visit == waitingVisit else { return }
        next()
    }

    private func open(_ target: Int, at date: Date) {
        arrivedFromIntro = index == 0 && target == 1
        index = target
        visit += 1
        isPaused = false
        clock = ActiveAnimationClock()
        updateClock(at: date)
    }

    private func updateClock(at date: Date) {
        clock.setRunning(hasStarted && !isPaused && isActive, at: date)
    }
}

extension RecapPlaybackModel where Slide == RecapSlide {
    convenience init(
        story: RecapStory,
        sleep: @escaping @MainActor (TimeInterval) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }
    ) {
        self.init(slides: story.slides, timing: { Timing(duration: $0 == .intro ? 11 : 7) }, sleep: sleep)
    }
}

extension RecapPlaybackModel where Slide == RecapSiteSlide {
    convenience init(story: RecapSiteStory) {
        self.init(slides: story.slides, timing: { Timing(duration: story.duration(of: $0), endsByItself: $0 != .quotes) })
    }
}
