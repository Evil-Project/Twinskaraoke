import SwiftUI

/// The site recap's card: the open slide, the tap zones and the chrome.
struct RecapSiteStage: View {
    let story: RecapSiteStory
    let model: RecapPlaybackModel<RecapSiteSlide>
    let sound: RecapSiteSound
    let play: () -> Void
    let openPersonalRecap: (() -> Void)?
    let close: () -> Void

    private var recap: KaraokeSiteRecap { story.recap }

    var body: some View {
        ZStack {
            if model.hasStarted {
                slide
                    .id(model.visit)
                    .transition(.identity)
                    .accessibilityElement(children: .contain)
                RecapTapZones(model: model)
                if model.isLast {
                    RecapSiteEndCard(recap: recap, replay: replay, openPersonalRecap: openPersonalRecap)
                        .id(model.visit)
                } else {
                    RecapSiteSignature(year: recap.year)
                }
            } else {
                RecapSiteStartScreen(year: recap.year, play: play)
            }
            RecapChrome(
                model: model, music: sound.music, style: model.hasStarted && model.isLast ? .finale : .plain,
                barCount: model.slides.count - 1, buttonsTop: 32, toggleSound: sound.toggleMuted, close: close
            )
        }
    }

    @ViewBuilder private var slide: some View {
        switch model.slide {
        case .hours: RecapSiteHoursSlide(recap: recap)
        case .radio: if let radio = recap.radio { RecapSiteRadioSlide(radio: radio) }
        case .listeners: RecapSiteListenersSlide(recap: recap)
        case .countries: RecapSiteCountriesSlide(traffic: recap.traffic)
        case .onRepeat: RecapSiteOnRepeatSlide(story: story)
        case .topFive: RecapSiteTopFiveSlide(songs: recap.topSongs)
        case .traffic: RecapSiteTrafficSlide(traffic: recap.traffic)
        case .covers: RecapSiteCoversSlide(story: story)
        case .artworks: RecapSiteArtworksSlide(recap: recap)
        case .soundbites: RecapSiteSoundbitesSlide(recap: recap, say: sound.say)
        case .channels: RecapSiteChannelsSlide(recap: recap)
        case .quotes: RecapSiteQuotesSlide(recap: recap, player: sound.quotes)
        case .playlists: RecapSitePlaylistsSlide(recap: recap)
        case .apps: RecapSiteAppsSlide(year: recap.year)
        case .end: RecapSiteEndArt()
        }
    }

    private func replay() { model.replay() }
}

/// The logo at the foot of a slide and the three sites' year at its head.
private struct RecapSiteSignature: View {
    let year: Int

    var body: some View {
        ZStack {
            RecapLogo(width: 214).recapPlaced(.topLeading, x: 22, y: 684)
            HStack(spacing: 6) {
                RecapSiteLogos(size: 26, spacing: 6)
                RecapText(text: String(year), size: 17)
            }
            .foregroundStyle(RecapPalette.plum)
            .padding(.init(top: 5, leading: 9, bottom: 5, trailing: 14))
            .background(RecapPalette.card, in: .capsule)
            .recapPlaced(.topLeading, x: 16, y: 34)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
