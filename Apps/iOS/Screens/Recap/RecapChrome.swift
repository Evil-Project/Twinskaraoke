import SwiftUI

/// The progress bars and buttons above every slide.
struct RecapChrome: View {
    let model: RecapPlaybackModel
    let music: RecapMusicPlayer
    let close: () -> Void
    @Environment(\.recapMinimumTarget) private var minimumTarget

    var body: some View {
        ZStack {
            if model.hasStarted {
                HStack(spacing: 5) {
                    ForEach(model.slides.indices, id: \.self) { index in
                        RecapProgressBar(model: model, index: index, tint: tint, track: track)
                    }
                }
                .frame(width: 400, height: 5)
                .recapPlaced(.top, y: 19)
                .accessibilityHidden(true)
                .allowsHitTesting(false)
            }
            HStack(spacing: 0) {
                if model.hasStarted, model.slide == .intro {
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
                           music.isMuted ? String(localized: "Turn music on") : String(localized: "Turn music off"),
                           action: music.toggleMuted)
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
            .background(backing)
            .recapPlaced(.topTrailing, x: 10, y: 50)
        }
    }

    private func button(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(label, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: minimumTarget, height: minimumTarget)
                .contentShape(.rect)
        }
    }

    private func skipIntro() { model.next() }
    private func togglePause() { model.togglePause() }

    private var isDark: Bool { model.hasStarted && (model.slide == .hours || model.slide == .share) }
    private var tint: Color { isDark ? .white : RecapPalette.control }

    private var track: Color {
        guard model.hasStarted else { return .clear }
        return switch model.slide {
        case .hours: .white.opacity(0.3)
        case .share: RecapPalette.plum.opacity(0.45)
        default: RecapPalette.control.opacity(0.22)
        }
    }

    /// Keeps the buttons readable over moving or detailed pictures.
    private var backing: Color {
        guard model.hasStarted else { return .clear }
        return switch model.slide {
        case .intro: RecapPalette.introPaper
        case .share: RecapPalette.control
        default: .clear
        }
    }
}

private struct RecapProgressBar: View {
    let model: RecapPlaybackModel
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
