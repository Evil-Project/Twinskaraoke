import SwiftUI

/// Draws from the seconds a slide has been moving: it stops with the story,
/// with the app, and under Reduce Motion or reduced effects, where `still` is
/// drawn instead.
struct RecapClock<Content: View>: View {
    /// Stops redrawing once everything has come to rest.
    var end: TimeInterval = .infinity
    /// The moment drawn when nothing may move.
    var still: TimeInterval = 0
    @ViewBuilder let content: (TimeInterval) -> Content

    @Environment(\.appReduceEffects) private var reduceEffects
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.recapIsPaused) private var isPaused
    @State private var clock = ActiveAnimationClock()
    @State private var hasEnded = false

    var body: some View {
        TimelineView(.animation(minimumInterval: DisplayRefreshRate.decorativeAnimationInterval, paused: !runs || hasEnded)) { context in
            content(reduceEffects ? still : min(end, clock.elapsed(at: context.date)))
        }
        .onChange(of: runs, initial: true) { _, running in clock.setRunning(running, at: .now) }
        .onDisappear { clock.setRunning(false, at: .now) }
        .task(id: runs) { await waitForEnd() }
    }

    private var runs: Bool { !reduceEffects && !isPaused && scenePhase == .active }

    private func waitForEnd() async {
        guard runs, end.isFinite, !hasEnded else { return }
        do { try await Task.sleep(for: .seconds(max(0, end - clock.elapsed(at: .now)) + 0.1)) } catch { return }
        hasEnded = true
    }
}
