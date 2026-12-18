import SwiftUI

/// The walkthrough's page dots, drawn like a page control but not one: the
/// walkthrough is mandatory, so the dots only show where you are and never
/// let you jump. The caller gives them their VoiceOver text.
struct SplashPageDots: View {
    let count: Int
    let current: Int
    @ScaledMetric(relativeTo: .caption) private var dotSize = 7.0
    @Environment(\.appReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: AM.Spacing.s) {
            ForEach(0 ..< count, id: \.self) { page in
                Circle()
                    .fill(page == current ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
                    .frame(width: dotSize, height: dotSize)
            }
        }
        .animation(reduceMotion ? AppMotion.crossFade : AppMotion.snap, value: current)
    }
}
