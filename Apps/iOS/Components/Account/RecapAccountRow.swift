import SwiftUI

/// Where the recap stays after its announcement on Home is gone.
struct RecapAccountRow: View {
    let year: Int
    let isNew: Bool
    let watch: () -> Void

    var body: some View {
        Button(action: watch) {
            HStack(spacing: AM.Spacing.m) {
                RecapThumbnail()
                VStack(alignment: .leading, spacing: 2) {
                    Text("Your \(String(year)) Recap", comment: "The placeholder is a year.")
                        .foregroundStyle(.primary)
                    Text("Top covers, listening time and streaks")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: AM.Spacing.s)
                if isNew {
                    Text("New")
                        .font(AM.Font.badge)
                        .foregroundStyle(Color.appBackground)
                        .padding(.horizontal, AM.Spacing.s)
                        .padding(.vertical, AM.Spacing.xs)
                        .background(Color.appAccent, in: .capsule)
                }
                Image(systemName: "chevron.right")
                    .font(AM.Font.chevron)
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .buttonStyle(PressableButtonStyle(scale: 0.98, dim: 0.82, haptic: .selection))
        .accessibilityIdentifier("Account.Recap")
    }
}

private struct RecapThumbnail: View {
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 44

    var body: some View {
        Color.appSecondaryBackground
            .overlay {
                if let art = RecapArt.image("key-art") {
                    Image(uiImage: art).resizable().scaledToFill()
                }
            }
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: AM.Radius.thumb, style: .continuous))
            .accessibilityHidden(true)
    }
}
