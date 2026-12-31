import SwiftUI

/// Whether the recap story is paused; its dancers stop with it.
extension EnvironmentValues {
    @Entry var recapIsPaused = false
}

/// A dancer, playing its frames in a loop. Used by the recap and by the card
/// that announces it.
struct RecapSprite: View {
    let name: String
    var scale: CGFloat = 1

    @Environment(\.appReduceEffects) private var reduceEffects
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.recapIsPaused) private var isPaused
    @State private var frames: [UIImage] = []
    @State private var clock = ActiveAnimationClock()
    @State private var isVisible = false

    var body: some View {
        if let dancer = RecapDancer.all[name] {
            TimelineView(.animation(minimumInterval: dancer.frameDuration / 2, paused: !runs)) { context in
                if let frame = frame(of: dancer, at: context.date) {
                    Image(uiImage: frame).resizable()
                } else {
                    Color.clear
                }
            }
            .frame(width: dancer.size.width * scale, height: dancer.size.height * scale)
            .accessibilityHidden(true)
            .task { frames = await RecapArt.frames(of: dancer) }
            .onAppear { isVisible = true }
            .onDisappear {
                isVisible = false
                clock.setRunning(false, at: .now)
            }
            .onChange(of: runs, initial: true) { _, running in clock.setRunning(running, at: .now) }
        }
    }

    private var runs: Bool {
        isVisible && !isPaused && !reduceEffects && scenePhase == .active && !ScrollPerformanceState.shared.isScrolling
    }

    private func frame(of dancer: RecapDancer, at date: Date) -> UIImage? {
        guard !frames.isEmpty else { return nil }
        return frames[Int(clock.elapsed(at: date) / dancer.frameDuration) % frames.count]
    }
}
