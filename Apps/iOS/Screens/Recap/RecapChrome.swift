import SwiftUI

/// The progress bars and buttons above every slide.
struct RecapChrome<Slide: Equatable & Sendable>: View {
    let model: RecapPlaybackModel<Slide>
    let music: RecapMusicPlayer
    let style: RecapChromeStyle
    /// The site recap has no bar for its last card.
    var barCount: Int?
    /// How far from the top the buttons start.
    var buttonsTop: CGFloat = 50
    var toggleSound: (() -> Void)?
    let close: () -> Void
    @Environment(\.recapMinimumTarget) private var minimumTarget

    var body: some View {
        ZStack {
            if model.hasStarted {
                HStack(spacing: 5) {
                    ForEach(0 ..< (barCount ?? model.slides.count), id: \.self) { index in
                        RecapProgressBar(model: model, index: index, tint: style.tint, track: style.track)
                    }
                }
                .frame(width: 400, height: 5)
                .recapPlaced(.top, y: 19)
                .accessibilityHidden(true)
                .allowsHitTesting(false)
            }
            HStack(spacing: 0) {
                if style == .intro {
                    Button(action: skipIntro) {
                        RecapText(text: String(localized: "Skip intro"), size: 16)
                            .foregroundStyle(RecapPalette.plum)
                            .padding(.horizontal, 12)
                            .frame(height: minimumTarget)
                            .contentShape(.rect)
                    }
                }
                if music.hasTracks {
                    button(music.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                           soundLabel,
                           action: toggleSound ?? music.toggleMuted)
                }
                if model.hasStarted, !model.isLast {
                    button(model.isPaused ? "play.fill" : "pause.fill",
                           model.isPaused ? String(localized: "Play") : String(localized: "Pause"),
                           action: togglePause)
                }
                button("xmark", String(localized: "Close recap"), action: close)
                    .accessibilityIdentifier("Recap.Close")
            }
            .buttonStyle(PressableButtonStyle(scale: 0.88, dim: 0.6, haptic: .selection))
            .background(style.backing)
            .recapPlaced(.topTrailing, x: 10, y: buttonsTop)
        }
    }

    private func button(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(label, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(style.tint)
                .frame(width: minimumTarget, height: minimumTarget)
                .contentShape(.rect)
        }
    }

    /// The site recap's button also turns off its voices and videos.
    private var soundLabel: String {
        if toggleSound == nil {
            return music.isMuted ? String(localized: "Turn music on") : String(localized: "Turn music off")
        }
        return music.isMuted ? String(localized: "Turn sound on") : String(localized: "Turn sound off")
    }

    private func skipIntro() { model.next() }
    private func togglePause() { model.togglePause() }
}

private struct RecapProgressBar<Slide: Equatable & Sendable>: View {
    let model: RecapPlaybackModel<Slide>
    let index: Int
    let tint: Color
    let track: Color

    var body: some View {
        track.overlay(alignment: .leading) {
            if index < model.index {
                tint
            } else if index == model.index {
                TimelineView(.animation(paused: model.isPaused || model.isLast)) { context in
                    tint.scaleEffect(x: model.isLast ? 1 : model.progress(at: context.date), anchor: .leading)
                }
            }
        }
    }
}
