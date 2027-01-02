import SwiftUI

/// The card itself: the open slide, the tap zones and the chrome.
struct RecapStage: View {
    let model: RecapPlaybackModel
    let music: RecapMusicPlayer
    let play: () -> Void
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
                if model.slide != .share { RecapTapZones(model: model) }
                if model.slide != .intro, model.slide != .share {
                    RecapSignature(recap: model.story.recap, isDark: model.slide == .hours, showsName: model.index > 1)
                }
                if model.slide == .share { RecapBackZone(model: model) }
            } else {
                RecapStartScreen(recap: model.story.recap, play: play)
            }
            RecapChrome(model: model, music: music, close: close)
        }
        .animation(model.arrivedFromIntro && !reduceMotion ? AppMotion.easeInOut(duration: 0.9) : nil, value: model.visit)
    }

    @ViewBuilder private var slide: some View {
        let story = model.story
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
        case .share: RecapShareSlide(story: story, replay: replay)
        }
    }

    private func replay() { model.replay() }
}

/// The left third goes back, the rest goes on.
private struct RecapTapZones: View {
    let model: RecapPlaybackModel

    var body: some View {
        HStack(spacing: 0) {
            Button(action: previous) { Color.clear.contentShape(.rect) }
                .frame(width: 140)
                .accessibilityLabel("Previous slide")
                .accessibilityIdentifier("Recap.Previous")
            Button(action: next) { Color.clear.contentShape(.rect) }
                .accessibilityLabel("Next slide")
                .accessibilityIdentifier("Recap.Next")
        }
        .buttonStyle(.plain)
    }

    private func previous() {
        AppHaptic.selection.play()
        model.previous()
    }

    private func next() {
        AppHaptic.selection.play()
        model.next()
    }
}

/// On the share card only the picture's left third goes back, so its buttons
/// stay free.
private struct RecapBackZone: View {
    let model: RecapPlaybackModel

    var body: some View {
        Button(action: previous) { Color.clear.contentShape(.rect) }
            .buttonStyle(.plain)
            .frame(width: 140, height: 330)
            .accessibilityLabel("Previous slide")
            .recapPlaced(.topLeading)
    }

    private func previous() {
        AppHaptic.selection.play()
        model.previous()
    }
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
