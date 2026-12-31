import SwiftUI

/// Announces the yearly recap above Home's first shelf, in the look of the
/// Bandle card. Gone for good once dismissed or watched.
struct RecapHomeCard: View {
    let year: Int
    let watch: () -> Void
    let dismiss: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: AM.Spacing.m) {
            Label("Karaoke Recap", systemImage: "sparkles")
                .font(AM.Font.eyebrow)
                .textCase(.uppercase)
                .foregroundStyle(Color.appAccent)
            VStack(alignment: .leading, spacing: AM.Spacing.xs) {
                Text("Your \(String(year)) Recap is here", comment: "The placeholder is a year.")
                    .font(AM.Font.groupHeader)
                    .foregroundStyle(.primary)
                Text("Top covers, listening time and streaks")
                    .font(AM.Font.tileCaption)
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            Button(action: watch) {
                RecapWatchLabel()
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .padding(.top, AM.Spacing.xs)
            .accessibilityIdentifier("Home.Recap.Watch")
        }
        .padding(AM.Spacing.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottomTrailing) {
            // At accessibility sizes the text needs the whole width.
            if !dynamicTypeSize.isAccessibilitySize {
                RecapSprite(name: RecapDancer.duo, scale: 0.56).padding(.trailing, AM.Spacing.l)
            }
        }
        .overlay(alignment: .topTrailing) {
            Button(action: dismiss) {
                Label("Dismiss", systemImage: "xmark")
                    .labelStyle(.iconOnly)
                    .font(AM.Font.eyebrow)
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(PressableButtonStyle(scale: 0.88, dim: 0.6))
            .accessibilityIdentifier("Home.Recap.Dismiss")
        }
        .background(Color.appSecondaryBackground, in: .rect(cornerRadius: AM.Radius.hero))
        .overlay {
            RoundedRectangle(cornerRadius: AM.Radius.hero, style: .continuous)
                .strokeBorder(Color.appDivider, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .frame(maxWidth: AM.Layout.wideContentMaxWidth)
        .padding(.horizontal, AM.Spacing.screenMargin)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("Home.Recap")
    }
}

/// White on the accent, except where the theme's accent is too light for it
/// (Neuro's cyan); there the theme's own dark background colour reads better.
private struct RecapWatchLabel: View {
    @Environment(\.self) private var environment

    var body: some View {
        Label("Watch", systemImage: "play.fill")
            .font(AM.Font.primaryAction)
            .foregroundStyle(isLight(Color.appAccent.resolve(in: environment)) ? Color.appBackground : .white)
    }

    private func isLight(_ color: Color.Resolved) -> Bool {
        0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue > 0.4
    }
}

#Preview("Recap Card") {
    RecapHomeCard(year: 2026, watch: {}, dismiss: {})
        .musicScreenBackground()
}
