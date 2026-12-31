import SwiftUI

/// On a wide screen the lines run on to both sides of the card, with a singer
/// on each.
struct RecapSidePanels: View {
    var body: some View {
        HStack(spacing: RecapCard.size.width) {
            panel(singer: "neuro-sing")
            panel(singer: "evil-sing")
        }
        .fixedSize()
        .accessibilityHidden(true)
    }

    private func panel(singer: String) -> some View {
        ZStack {
            ForEach(["line-purple", "line-blue", "line-pink", "line-blue-2"].enumerated(), id: \.element) { index, picture in
                RecapLine(picture: picture, delay: Double(index) * 0.2)
            }
            RecapSprite(name: singer, scale: 1.7).recapPlaced(.bottom, y: 41)
        }
        .frame(width: RecapCard.size.width, height: RecapCard.size.height)
    }
}
