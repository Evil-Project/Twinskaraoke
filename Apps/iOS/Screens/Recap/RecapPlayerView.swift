import SwiftUI

/// The full-screen recap: a start screen, then the story, on a fixed card
/// scaled to the screen.
struct RecapPlayerView: View {
    let recap: KaraokeRecap
    /// Called once the listener starts it.
    let started: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.appReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @State private var model: RecapPlaybackModel
    @State private var music: RecapMusicPlayer

    init(recap: KaraokeRecap, started: @escaping () -> Void) {
        self.recap = recap
        self.started = started
        _model = State(initialValue: RecapPlaybackModel(story: RecapStory(recap: recap)))
        _music = State(initialValue: RecapMusicPlayer(tracks: recap.topSongs.compactMap(\.playbackURL)))
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                background.ignoresSafeArea()
                if proxy.size.width >= RecapCard.wideMinimumWidth {
                    RecapSidePanels().scaleEffect(RecapCard.scale(in: proxy.size))
                }
                RecapStage(model: model, music: music, play: play, close: close)
                    .environment(\.recapMinimumTarget, RecapCard.minimumTarget(in: proxy.size))
                    .frame(width: RecapCard.size.width, height: RecapCard.size.height)
                    .clipped()
                    .scaleEffect(RecapCard.scale(in: proxy.size))
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .ignoresSafeArea()
        .statusBarHidden()
        .environment(\.recapIsPaused, model.isPaused)
        .environment(\.colorScheme, .light)
        .task(id: waitKey) { await advanceWhenDone() }
        .onChange(of: scenePhase) { _, phase in sceneChanged(to: phase) }
        .onDisappear { music.stop() }
        .accessibilityAction(.escape, close)
    }

    /// Fills what the card leaves free, in the colour of its slide.
    private var background: Color {
        guard model.hasStarted else { return RecapPalette.paper }
        return switch model.slide {
        case .intro: RecapPalette.introPaper
        case .hours: RecapPalette.night
        case .share: RecapPalette.share
        default: RecapPalette.paper
        }
    }

    private struct WaitKey: Equatable {
        var visit: Int
        var isPaused: Bool
        var isActive: Bool
        var movesByItself: Bool
    }

    /// With Reduce Motion or VoiceOver on, the listener taps through the
    /// slides: text would leave before it has been read out.
    private var movesByItself: Bool { !reduceMotion && !voiceOverEnabled }

    private var waitKey: WaitKey {
        WaitKey(visit: model.visit, isPaused: model.isPaused, isActive: scenePhase == .active, movesByItself: movesByItself)
    }

    private func advanceWhenDone() async {
        guard movesByItself, scenePhase == .active else { return }
        await model.waitForNextSlide()
    }

    private func play() {
        started()
        model.start()
        music.start()
    }

    private func close() {
        music.stop()
        dismiss()
    }

    private func sceneChanged(to phase: ScenePhase) {
        model.setActive(phase == .active)
        if phase == .background { music.suspend() } else if phase == .active { music.resume() }
    }
}
