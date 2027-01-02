import SDWebImage
import SwiftUI

/// The website's year for everyone: a start screen, then the story.
struct RecapSitePlayerView: View {
    /// Called once the listener starts it.
    let started: () -> Void
    /// Nil for listeners without a recap of their own.
    let openPersonalRecap: (() -> Void)?
    let close: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.recapMovesByItself) private var movesByItself
    @State private var story: RecapSiteStory
    @State private var model: RecapPlaybackModel<RecapSiteSlide>
    @State private var sound: RecapSiteSound

    init(recap: KaraokeSiteRecap, started: @escaping () -> Void, openPersonalRecap: (() -> Void)?, close: @escaping () -> Void) {
        self.started = started
        self.openPersonalRecap = openPersonalRecap
        self.close = close
        let story = RecapSiteStory(recap: recap)
        let theme = UserDefaults.standard.string(forKey: AppearanceMode.storageKey) ?? ""
        _story = State(initialValue: story)
        _model = State(initialValue: RecapPlaybackModel(story: story))
        _sound = State(initialValue: RecapSiteSound(recap: recap, firstSong: RecapSiteStory.firstSong(theme: theme)))
    }

    var body: some View {
        RecapScreen(background: background, isPaused: model.isPaused, close: close) {
            RecapSiteStage(story: story, model: model, sound: sound, play: play, openPersonalRecap: openPersonalRecap, close: close)
        }
        .recapAdvances(model)
        .onChange(of: model.visit) { sound.show(model.slide) }
        .onChange(of: isHeld) { _, held in sound.setPaused(held) }
        .onChange(of: sound.quotes.isFinished) { _, finished in
            if finished, model.slide == .quotes, movesByItself { model.next() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { sound.music.suspend() } else if phase == .active { sound.music.resume() }
        }
        .onDisappear { sound.stop() }
    }

    private var isHeld: Bool { model.isPaused || scenePhase != .active }

    private var background: Color {
        model.hasStarted && model.isLast ? RecapPalette.share : RecapPalette.paper
    }

    /// The artworks that are there from the start of their slide, so they show
    /// at once. The rest load as the rings turn.
    private func loadAhead() {
        let first = RecapArtworkWall.ringCount * RecapArtworkWall.cardCount
        SDWebImagePrefetcher.shared.prefetchURLs(story.recap.artworks.prefix(first).compactMap { URL(string: $0.imageUrl) })
    }

    private func play() {
        started()
        sound.start()
        loadAhead()
        model.start()
    }
}
