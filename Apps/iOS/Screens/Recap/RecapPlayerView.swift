import SwiftUI

/// The listener's own recap: a start screen, then the story.
struct RecapPlayerView: View {
    /// Called once the listener starts it.
    let started: () -> Void
    /// Nil while the site recap can't be shown.
    let openSiteRecap: (() -> Void)?
    let close: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var story: RecapStory
    @State private var model: RecapPlaybackModel<RecapSlide>
    @State private var music: RecapMusicPlayer

    init(recap: KaraokeRecap, started: @escaping () -> Void, openSiteRecap: (() -> Void)?, close: @escaping () -> Void) {
        self.started = started
        self.openSiteRecap = openSiteRecap
        self.close = close
        let story = RecapStory(recap: recap)
        _story = State(initialValue: story)
        _model = State(initialValue: RecapPlaybackModel(story: story))
        _music = State(initialValue: RecapMusicPlayer(tracks: recap.topSongs.compactMap(\.playbackURL)))
    }

    var body: some View {
        RecapScreen(background: background, isPaused: model.isPaused, close: close) {
            RecapStage(story: story, model: model, music: music, play: play, openSiteRecap: openSiteRecap, close: close)
        }
        .recapAdvances(model)
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { music.suspend() } else if phase == .active { music.resume() }
        }
        .onDisappear { music.stop() }
    }

    private var background: Color {
        guard model.hasStarted else { return RecapPalette.paper }
        return switch model.slide {
        case .intro: RecapPalette.introPaper
        case .hours: RecapPalette.night
        case .share: RecapPalette.share
        default: RecapPalette.paper
        }
    }

    private func play() {
        started()
        model.start()
        music.start()
    }
}
