import SwiftUI

/// Every slide is laid out on this fixed card, which is then scaled to the
/// screen, as on the website. Positions and sizes in the slides are its CSS
/// pixels, which is why they aren't `AM` tokens.
enum RecapCard {
    static let size = CGSize(width: 432, height: 768)

    static func scale(in available: CGSize) -> CGFloat {
        let fit = min(available.width / size.width, available.height / size.height)
        // On a wide screen the card keeps a margin and stops growing.
        guard available.width >= wideMinimumWidth else { return max(0.3, fit) }
        return max(0.3, min((available.height - 32) / size.height, 1.25))
    }

    static let wideMinimumWidth: CGFloat = 900

    /// 44 points on the screen, measured on the card.
    static func minimumTarget(in available: CGSize) -> CGFloat {
        44 / min(1, scale(in: available))
    }
}

extension EnvironmentValues {
    /// The smallest side a button on the card may have.
    @Entry var recapMinimumTarget: CGFloat = 44
}

extension View {
    /// Places the view on the card, `x` and `y` in from the aligned edges.
    func recapPlaced(_ alignment: Alignment, x: CGFloat = 0, y: CGFloat = 0) -> some View {
        padding(alignment.horizontal == .trailing ? .trailing : .leading, x)
            .padding(alignment.vertical == .bottom ? .bottom : .top, y)
            .frame(width: RecapCard.size.width, height: RecapCard.size.height, alignment: alignment)
    }

    /// Fades and rises into place when its slide opens.
    func recapRise(_ delay: TimeInterval = 0) -> some View {
        modifier(RecapRise(delay: delay))
    }
}

private struct RecapRise: ViewModifier {
    let delay: TimeInterval
    @Environment(\.appReduceMotion) private var reduceMotion
    @State private var hasRisen = false

    func body(content: Content) -> some View {
        content
            .opacity(hasRisen || reduceMotion ? 1 : 0)
            .offset(y: hasRisen || reduceMotion ? 0 : 22)
            .onAppear {
                withAnimation(AppMotion.gentle.delay(delay)) { hasRisen = true }
            }
    }
}
