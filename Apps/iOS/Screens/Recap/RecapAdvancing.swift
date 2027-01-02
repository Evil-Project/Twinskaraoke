import SwiftUI

extension View {
    /// Opens the next slide when the current one has run out.
    func recapAdvances(_ model: RecapPlaybackModel<some Equatable & Sendable>) -> some View {
        modifier(RecapAdvancing(model: model))
    }
}

private struct RecapAdvancing<Slide: Equatable & Sendable>: ViewModifier {
    let model: RecapPlaybackModel<Slide>
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.recapMovesByItself) private var movesByItself

    func body(content: Content) -> some View {
        content
            .task(id: waitKey) { await advanceWhenDone() }
            .onChange(of: scenePhase) { _, phase in model.setActive(phase == .active) }
    }

    private struct WaitKey: Equatable {
        var visit: Int
        var isPaused: Bool
        var isActive: Bool
        var movesByItself: Bool
    }

    private var waitKey: WaitKey {
        WaitKey(visit: model.visit, isPaused: model.isPaused, isActive: scenePhase == .active, movesByItself: movesByItself)
    }

    private func advanceWhenDone() async {
        guard movesByItself, scenePhase == .active else { return }
        await model.waitForNextSlide()
    }
}

extension EnvironmentValues {
    /// With Reduce Motion or VoiceOver on, the listener taps through the
    /// slides: text would leave before it has been read out.
    var recapMovesByItself: Bool { !appReduceMotion && !accessibilityVoiceOverEnabled }
}
