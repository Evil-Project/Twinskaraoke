import SwiftUI
import Testing
import UIKit
@testable import Twinskaraoke

@MainActor
@Observable
private final class MarqueeHostState {
    var text = "A title that is far too long for its row"
    var repeats: Bool
    var isPaused = true
    var scenePhase = ScenePhase.active

    init(repeats: Bool) {
        self.repeats = repeats
    }
}

private struct MarqueeHost: View {
    let state: MarqueeHostState

    var body: some View {
        MarqueeText(
            text: state.text, font: .body, color: .black,
            speed: MarqueeTextRestTests.speed, startDelay: MarqueeTextRestTests.dwell,
            isPaused: state.isPaused, repeats: state.repeats
        )
        .frame(width: 100, height: 40)
        .background(.white)
        .environment(\.scenePhase, state.scenePhase)
    }
}

/// While nothing plays, a title scrolls once and then rests. Rendered, because
/// what counts is what the timeline makes of it.
@MainActor
@Suite("Marquee at rest", .serialized)
struct MarqueeTextRestTests {
    /// A pass of the title takes less than a second.
    fileprivate static let speed: CGFloat = 400
    fileprivate static let dwell: TimeInterval = 0.2
    /// Much longer than the dwell, so a title that repeats never stands still
    /// for it.
    private static let stillness: Duration = .seconds(1)

    @Test("Without repeating, the title scrolls once and rests at its start")
    func restsAfterOnePass() async throws {
        try await withMarquee(repeats: false) { _, start, picture in
            try await waitUntil("it scrolls") { picture() != start }
            try await waitUntilStill("it rests at its start", picture) { $0 == start }
        }
    }

    @Test("A title that stops repeating in the middle of a pass finishes it")
    func finishesItsPass() async throws {
        try await withMarquee(repeats: true) { state, start, picture in
            try await waitUntil("it scrolls") { picture() != start }
            state.repeats = false
            try await waitUntilStill("it rests at its start", picture) { $0 == start }
        }
    }

    @Test("A resting title scrolls again once it repeats")
    func scrollsAgain() async throws {
        try await withMarquee(repeats: false) { state, start, picture in
            try await waitUntil("it scrolls") { picture() != start }
            try await waitUntilStill("it rests at its start", picture) { $0 == start }

            state.repeats = true
            for _ in 0 ..< 2 {
                try await waitUntil("it scrolls again") { picture() != start }
                try await waitUntil("it is back at its start") { picture() == start }
            }
        }
    }

    @Test("A title interrupted by leaving the app finishes its pass afterwards")
    func finishesAfterTheBackground() async throws {
        try await withMarquee(repeats: false) { state, start, picture in
            try await waitUntil("it scrolls") { picture() != start }
            state.scenePhase = .background
            // Longer than the rest of the pass.
            let interrupted = try await waitUntilStill("it stops where it is", picture) { $0 != start }

            state.scenePhase = .active
            var pictures = Set<Data>()
            try await waitUntilStill("it rests at its start", {
                let current = picture()
                pictures.insert(current)
                return current
            }, where: { $0 == start })
            #expect(!pictures.subtracting([start, interrupted]).isEmpty, "It jumped to its start.")
        }
    }

    @Test("A new title scrolls once, too")
    func newTitleScrollsOnce() async throws {
        try await withMarquee(repeats: false) { state, start, picture in
            try await waitUntil("it scrolls") { picture() != start }
            try await waitUntilStill("it rests at its start", picture) { $0 == start }

            state.text = "Another title that does not fit into its row"
            var pictures = Set<Data>()
            try await waitUntilStill("the new title rests", {
                let current = picture()
                pictures.insert(current)
                return current
            }, where: { $0 != start })
            // The old title, the new one at its start, and what it looks like
            // on its way.
            #expect(pictures.count > 3)
        }
    }

    // MARK: Helpers

    /// Runs `body` with a title that starts to scroll, and its picture from
    /// before that.
    private func withMarquee(
        repeats: Bool, _ body: (MarqueeHostState, _ start: Data, _ picture: () -> Data) async throws -> Void
    ) async throws {
        let state = MarqueeHostState(repeats: repeats)
        let host = UIHostingController(rootView: MarqueeHost(state: state))
        // The status bar's inset would push the title out of this small window.
        host.safeAreaRegions = []
        let window = makeTestWindow(frame: CGRect(x: 0, y: 0, width: 100, height: 40))
        window.rootViewController = host
        window.isHidden = false
        defer {
            window.isHidden = true
            window.rootViewController = nil
        }
        // What is on screen, without waiting for an update: that wait stops the
        // timeline.
        func picture() -> Data {
            UIGraphicsImageRenderer(bounds: host.view.bounds).image { _ in
                host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: false)
            }.pngData() ?? Data()
        }
        let empty = picture()
        let start = try await waitUntilStill("the title is there", picture, for: .milliseconds(200)) { $0 != empty }
        state.isPaused = false
        try await body(state, start, picture)
    }

    /// The picture, once it is an expected one that no longer changes.
    @discardableResult
    private func waitUntilStill(
        _ goal: Comment, _ picture: () -> Data, for stillness: Duration = stillness, where isExpected: (Data) -> Bool
    ) async throws -> Data {
        var last = picture()
        var since = ContinuousClock.now
        try await waitUntil(goal) {
            let current = picture()
            if current != last { (last, since) = (current, .now) }
            return isExpected(current) && ContinuousClock.now - since >= stillness
        }
        return last
    }

    private func waitUntil(_ goal: Comment, _ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(10)
        while !condition() {
            try #require(ContinuousClock.now < deadline, goal)
            try await Task.sleep(for: .milliseconds(15))
        }
    }
}
