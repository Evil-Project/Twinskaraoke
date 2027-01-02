import SwiftUI

/// Where a recap stays after its announcement on Home is gone.
struct RecapAccountRow: View {
    let kind: RecapKind
    let year: Int
    let isNew: Bool
    let watch: () -> Void

    var body: some View {
        Button(action: watch) {
            HStack(spacing: AM.Spacing.m) {
                RecapThumbnail(picture: kind == .personal ? "key-art" : "site-radio-disc")
                VStack(alignment: .leading, spacing: 2) {
                    title
                        .foregroundStyle(.primary)
                    caption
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
        .accessibilityIdentifier(kind == .personal ? "Account.Recap" : "Account.SiteRecap")
    }

    private var title: Text {
        switch kind {
        case .personal: Text("Your \(String(year)) Recap", comment: "The placeholder is a year.")
        case .site: Text("Karaoke Player \(String(year)) Recap", comment: "The website's recap for everyone. The placeholder is a year.")
        }
    }

    private var caption: Text {
        switch kind {
        case .personal: Text("Top covers, listening time and streaks")
        case .site: Text("Top covers, artworks and quotes of the year")
        }
    }
}

private struct RecapThumbnail: View {
    let picture: String
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 44

    var body: some View {
        Color.appSecondaryBackground
            .overlay {
                if let art = RecapArt.image(picture) {
                    Image(uiImage: art).resizable().scaledToFill()
                }
            }
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: AM.Radius.thumb, style: .continuous))
            .accessibilityHidden(true)
    }
}
