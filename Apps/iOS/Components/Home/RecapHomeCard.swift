import SwiftUI

/// Announces the yearly recaps above Home's first shelf, in the look of the
/// Bandle card. Gone for good once dismissed or watched.
struct RecapHomeCard: View {
    let year: Int
    /// Nil for listeners without a recap of their own, also signed out.
    let watchPersonal: (() -> Void)?
    /// Nil while the site's recap can't be shown.
    let watchSite: (() -> Void)?
    let dismiss: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: AM.Spacing.m) {
            Label("Karaoke Recap", systemImage: "sparkles")
                .font(AM.Font.eyebrow)
                .textCase(.uppercase)
                .foregroundStyle(Color.appAccent)
            VStack(alignment: .leading, spacing: AM.Spacing.xs) {
                title
                    .font(AM.Font.groupHeader)
                    .foregroundStyle(.primary)
                caption
                    .font(AM.Font.tileCaption)
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            RecapWatchButtons(watchPersonal: watchPersonal, watchSite: watchSite)
                .padding(.top, AM.Spacing.xs)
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

    private var title: Text {
        watchPersonal == nil
            ? Text("The \(String(year)) Karaoke Recap is here", comment: "The placeholder is a year.")
            : Text("Your \(String(year)) Recap is here", comment: "The placeholder is a year.")
    }

    private var caption: Text {
        watchPersonal == nil
            ? Text("Top covers, artworks and quotes of the year")
            : Text("Top covers, listening time and streaks")
    }
}

/// One or both recaps, as wide as the longer name.
private struct RecapWatchButtons: View {
    let watchPersonal: (() -> Void)?
    let watchSite: (() -> Void)?

    var body: some View {
        VStack(spacing: AM.Spacing.s) {
            if let watchPersonal {
                Button(action: watchPersonal) {
                    RecapWatchLabel(title: watchSite == nil ? Text("Watch") : Text("Your recap"))
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("Home.Recap.Watch")
                if let watchSite {
                    Button(action: watchSite) {
                        RecapButtonLabel(title: Text("Site recap", comment: "Plays the Karaoke Player website's recap, which is the same for everyone."))
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("Home.Recap.WatchSite")
                }
            } else if let watchSite {
                Button(action: watchSite) { RecapWatchLabel(title: Text("Watch")) }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("Home.Recap.WatchSite")
            }
        }
        .buttonBorderShape(.capsule)
        .fixedSize(horizontal: true, vertical: false)
    }
}

private struct RecapButtonLabel: View {
    let title: Text

    var body: some View {
        Label { title } icon: { Image(systemName: "play.fill") }
            .font(AM.Font.primaryAction)
            .frame(maxWidth: .infinity)
    }
}

/// White on the accent, except where the theme's accent is too light for it
/// (Neuro's cyan); there the theme's own dark background colour reads better.
private struct RecapWatchLabel: View {
    let title: Text
    @Environment(\.self) private var environment

    var body: some View {
        RecapButtonLabel(title: title)
            .foregroundStyle(isLight(Color.appAccent.resolve(in: environment)) ? Color.appBackground : .white)
    }

    private func isLight(_ color: Color.Resolved) -> Bool {
        0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue > 0.4
    }
}

#Preview("Recap Card") {
    VStack {
        RecapHomeCard(year: 2026, watchPersonal: {}, watchSite: {}, dismiss: {})
        RecapHomeCard(year: 2026, watchPersonal: nil, watchSite: {}, dismiss: {})
    }
    .musicScreenBackground()
}
