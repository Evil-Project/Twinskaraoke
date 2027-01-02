import SwiftUI

/// The twins run past below the list, again and again.
struct RecapRunners: View {
    @Environment(\.appReduceEffects) private var reduceEffects
    @Environment(\.recapIsPaused) private var isPaused
    @Environment(\.scenePhase) private var scenePhase
    @State private var clock = ActiveAnimationClock()

    var body: some View {
        TimelineView(.animation(minimumInterval: DisplayRefreshRate.decorativeAnimationInterval, paused: !runs)) { context in
            HStack(alignment: .bottom, spacing: 14) {
                RecapSprite(name: "neuro-run", scale: 0.62)
                RecapSprite(name: "evil-run", scale: 0.62)
            }
            .offset(x: offset(at: context.date))
        }
        .recapPlaced(.bottomLeading, x: 262, y: 86)
        .onChange(of: runs, initial: true) { _, running in clock.setRunning(running, at: .now) }
        .onDisappear { clock.setRunning(false, at: .now) }
    }

    private var runs: Bool { !reduceEffects && !isPaused && scenePhase == .active }

    private func offset(at date: Date) -> CGFloat {
        guard !reduceEffects else { return 0 }
        let elapsed = clock.elapsed(at: date) - 0.8
        guard elapsed > 0 else { return 200 }
        return 200 - 640 * (elapsed.truncatingRemainder(dividingBy: 5.5) / 5.5)
    }
}
