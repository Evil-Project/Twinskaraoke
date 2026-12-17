import SwiftUI

/// One numbered release-note headline. An entry with detail lines opens and
/// closes them with its own chevron; an entry without details is plain text.
struct SplashReleaseNoteRow: View {
    let number: Int
    let entry: SplashReleaseNotes.Entry
    @State private var isExpanded = false
    /// Apple's minimum touch target. A one-line headline is about half that,
    /// and the whole row, not just the chevron, is the button.
    private static let minimumTapHeight: CGFloat = 44
    @Environment(\.appReduceMotion) private var reduceMotion

    var body: some View {
        let details = entry.detailLines
        VStack(alignment: .leading, spacing: AM.Spacing.xs) {
            if details.isEmpty {
                // Same height as a headline with details, so the list keeps one rhythm.
                headline
                    .frame(minHeight: Self.minimumTapHeight)
                    .accessibilityElement(children: .combine)
            } else {
                Button(action: toggle) {
                    HStack(alignment: .firstTextBaseline, spacing: AM.Spacing.s) {
                        headline
                        Spacer(minLength: AM.Spacing.s)
                        Image(systemName: "chevron.down")
                            .font(AM.Font.chevron)
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: Self.minimumTapHeight)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(entry.headline))
                .accessibilityValue(isExpanded ? Text("Expanded") : Text("Collapsed"))
                .accessibilityHint(isExpanded ? Text("Hides the details.") : Text("Shows the details."))
                .accessibilityIdentifier("Splash.Changelog.Entry.\(entry.id)")

                if isExpanded {
                    VStack(alignment: .leading, spacing: AM.Spacing.xs) {
                        ForEach(details.enumerated(), id: \.offset) { _, line in
                            Label(line, systemImage: "minus")
                                .labelStyle(.titleAndIcon)
                        }
                    }
                    .padding(.leading, AM.Spacing.xl)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                }
            }
        }
        .clipped()
    }

    private var headline: some View {
        HStack(alignment: .firstTextBaseline, spacing: AM.Spacing.s) {
            Text("\(number).").monospacedDigit()
            Text(entry.headline)
        }
    }

    private func toggle() {
        withOptionalAnimation(reduceMotion ? AppMotion.crossFade : AppMotion.quick) {
            isExpanded.toggle()
        }
    }
}
