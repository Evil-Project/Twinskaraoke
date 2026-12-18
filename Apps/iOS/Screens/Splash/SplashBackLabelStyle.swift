import SwiftUI

/// Chevron and title, or the chevron alone. The button keeps "Back" as its
/// VoiceOver label either way.
struct SplashBackLabelStyle: LabelStyle {
    let iconOnly: Bool

    func makeBody(configuration: Configuration) -> some View {
        if iconOnly {
            configuration.icon
        } else {
            HStack(spacing: AM.Spacing.xs) {
                configuration.icon
                configuration.title
            }
        }
    }
}
