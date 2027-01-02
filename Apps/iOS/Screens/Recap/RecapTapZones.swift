import SwiftUI

/// The left third goes back, the rest goes on. On the last card only the
/// picture's left third goes back, so its buttons stay free.
struct RecapTapZones<Slide: Equatable & Sendable>: View {
    let model: RecapPlaybackModel<Slide>

    var body: some View {
        HStack(spacing: 0) {
            Button(action: previous) { Color.clear.contentShape(.rect) }
                .frame(width: 140, height: model.isLast ? 260 : nil)
                .accessibilityLabel("Previous slide")
                .accessibilityIdentifier("Recap.Previous")
            if !model.isLast {
                Button(action: next) { Color.clear.contentShape(.rect) }
                    .accessibilityLabel("Next slide")
                    .accessibilityIdentifier("Recap.Next")
            }
        }
        .buttonStyle(.plain)
        .recapPlaced(.topLeading)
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
