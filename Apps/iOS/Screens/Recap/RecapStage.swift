import SwiftUI

/// The card itself: the open slide, the tap zones and the chrome.
struct RecapStage: View {
    let story: RecapStory
    let model: RecapPlaybackModel<RecapSlide>
    let music: RecapMusicPlayer
    let play: () -> Void
    /// Nil while the site recap can't be shown.
    let openSiteRecap: (() -> Void)?
    let close: () -> Void
    @Environment(\.appReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if model.hasStarted {
                if model.slide == .intro || model.arrivedFromIntro {
                    RecapIntroVideo(visit: model.visit, isPlaying: model.slide == .intro && !model.isPaused && !reduceMotion)
                }
                if model.slide == .intro {
                    RecapText(text: String(
                        localized: "Intro art by \(RecapCredits.introArt)",
                        comment: "Karaoke Recap. The placeholder is an artist's name."
                    ), size: 16)
                        .foregroundStyle(RecapPalette.control)
                        .recapPlaced(.bottomTrailing, x: 20, y: 22)
                }
                slide
                    .id(model.visit)
                    .transition(model.arrivedFromIntro ? .asymmetric(insertion: .opacity, removal: .identity) : .identity)
                    .accessibilityElement(children: .contain)
                RecapTapZones(model: model)
                if model.slide != .intro, model.slide != .share {
                    RecapSignature(recap: story.recap, isDark: model.slide == .hours, showsName: model.index > 1)
                }
            } else {
                RecapStartScreen(recap: story.recap, play: play)
            }
            RecapChrome(model: model, music: music, style: style, close: close)
        }
        .animation(model.arrivedFromIntro && !reduceMotion ? AppMotion.easeInOut(duration: 0.9) : nil, value: model.visit)
    }

    @ViewBuilder private var slide: some View {
        switch model.slide {
        case .intro: EmptyView()
        case .minutes: RecapMinutesSlide(recap: story.recap)
        case .team: RecapTeamSlide(story: story)
        case .topSong: RecapTopSongSlide(songs: story.recap.topSongs)
        case .topFive: RecapTopFiveSlide(songs: story.recap.topSongs)
        case .hours: RecapHoursSlide(story: story)
        case .streak: RecapStreakSlide(story: story)
        case .bandle:
            if let bandle = story.recap.bandle { RecapBandleSlide(bandle: bandle, bestTry: story.bestBandleTry) }
        case .badges: RecapBadgesSlide(badges: story.recap.badges ?? [], year: story.recap.year)
        case .share: RecapShareSlide(story: story, replay: replay, openSiteRecap: openSiteRecap)
        }
    }

    private var style: RecapChromeStyle {
        guard model.hasStarted else { return .plain }
        return switch model.slide {
        case .intro: .intro
        case .hours: .night
        case .share: .finale
        default: .plain
        }
    }

    private func replay() { model.replay() }
}

/// The logo at the foot of a slide and the listener's name at its head.
private struct RecapSignature: View {
    let recap: KaraokeRecap
    let isDark: Bool
    let showsName: Bool

    var body: some View {
        ZStack {
            RecapLogo(width: 214)
                .colorMultiply(isDark ? .clear : .white)
                .overlay {
                    if isDark { Color.white.mask { RecapLogo(width: 214) } }
                }
                .recapPlaced(.topLeading, x: 22, y: 684)
            if showsName {
                HStack(spacing: 8) {
                    RecapAvatar(url: recap.avatarUrl, size: 34, lineWidth: 2)
                    RecapText(text: recap.username, size: 16)
                        .foregroundStyle(RecapPalette.plum)
                        .lineLimit(1)
                }
                .padding(.init(top: 3, leading: 3, bottom: 3, trailing: 14))
                .background(RecapPalette.card, in: .capsule)
                .frame(maxWidth: 250, alignment: .leading)
                .recapPlaced(.topLeading, x: 16, y: 34)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
