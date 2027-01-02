import SwiftUI

/// The full-screen frame both recaps play in: a fixed card scaled to the
/// screen, with the lines and a singer on each side when there is room.
struct RecapScreen<Stage: View>: View {
    /// Fills what the card leaves free, in the colour of its slide.
    let background: Color
    let isPaused: Bool
    let close: () -> Void
    @ViewBuilder let stage: Stage

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                background.ignoresSafeArea()
                if proxy.size.width >= RecapCard.wideMinimumWidth {
                    RecapSidePanels().scaleEffect(RecapCard.scale(in: proxy.size))
                }
                stage
                    .environment(\.recapMinimumTarget, RecapCard.minimumTarget(in: proxy.size))
                    .frame(width: RecapCard.size.width, height: RecapCard.size.height)
                    .clipped()
                    .scaleEffect(RecapCard.scale(in: proxy.size))
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .ignoresSafeArea()
        .statusBarHidden()
        .environment(\.recapIsPaused, isPaused)
        .environment(\.colorScheme, .light)
        .accessibilityAction(.escape, close)
    }
}
