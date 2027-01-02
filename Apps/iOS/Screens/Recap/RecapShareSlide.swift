import SwiftUI

struct RecapShareSlide: View {
    let story: RecapStory
    let replay: () -> Void
    /// Nil while the site recap can't be shown.
    var openSiteRecap: (() -> Void)?
    @Environment(\.recapMinimumTarget) private var minimumTarget
    /// Picked again every time the slide opens.
    @State private var dancers = RecapDancer.finale()

    private var recap: KaraokeRecap { story.recap }

    var body: some View {
        ZStack {
            RecapPalette.share
            if let art = RecapArt.image("key-art") {
                Image(uiImage: art).resizable().accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(dancers.enumerated(), id: \.element) { index, dancer in
                        RecapSprite(name: dancer, scale: 0.95).recapRise(index == 0 ? 0.5 : 0.8)
                    }
                }
                .padding(.leading, 8)
                card
            }
            .frame(width: 392)
            .recapPlaced(.bottom, y: 20)
            .recapRise()
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                RecapAvatar(url: recap.avatarUrl, size: 68)
                VStack(alignment: .leading, spacing: 5) {
                    RecapText(text: recap.username, size: 25, lineHeight: 1.1).lineLimit(1)
                    RecapLogo(width: 182)
                }
            }
            Grid(alignment: .topLeading, horizontalSpacing: 16, verticalSpacing: 12) {
                GridRow {
                    fact(String(localized: "Minutes listened"), recap.minutesListened.formatted())
                    fact(String(localized: "Most played cover"), recap.topSongs.first?.title ?? "")
                }
                GridRow {
                    fact(String(localized: "Your side", comment: "Karaoke Recap: the listener's team, Neuro or Evil."),
                         String(localized: "Team \(story.teamName)", comment: "Karaoke Recap: a singer's name, such as Neuro, Evil or Twins."))
                    fact(String(localized: "Longest streak"), String(localized: "\(story.streakDays) days"))
                }
            }
            RecapFittedText(text: RecapCredits.line, size: 15).foregroundStyle(RecapPalette.control)
            HStack(spacing: 10) {
                if let url = recap.shareURL {
                    ShareLink(item: url) {
                        RecapText(text: String(localized: "Share recap"), size: 17)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: max(48, minimumTarget))
                            .background(RecapPalette.pink)
                            .contentShape(.rect)
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.98, dim: 0.9, haptic: .selection))
                    .accessibilityIdentifier("Recap.Share")
                }
                Button(action: replay) {
                    RecapText(text: String(localized: "Replay"), size: 17)
                        .foregroundStyle(RecapPalette.control)
                        .padding(.horizontal, 18)
                        .frame(maxWidth: recap.shareURL == nil ? .infinity : nil)
                        .frame(height: max(48, minimumTarget))
                        .background(RecapPalette.card)
                        .overlay { Rectangle().strokeBorder(RecapPalette.pink, lineWidth: 2) }
                        .contentShape(.rect)
                }
                .buttonStyle(PressableButtonStyle(scale: 0.98, dim: 0.9, haptic: .selection))
                .accessibilityIdentifier("Recap.Replay")
            }
            if let openSiteRecap {
                Button(action: openSiteRecap) {
                    RecapFittedText(text: String(localized: "See the site recap"), size: 17)
                        .foregroundStyle(RecapPalette.control)
                        .frame(maxWidth: .infinity)
                        .frame(height: max(48, minimumTarget))
                        .overlay { Rectangle().strokeBorder(RecapPalette.pink, lineWidth: 2) }
                        .contentShape(.rect)
                }
                .buttonStyle(PressableButtonStyle(scale: 0.98, dim: 0.9, haptic: .selection))
                .accessibilityIdentifier("Recap.OpenSite")
            }
        }
        .foregroundStyle(RecapPalette.plum)
        .padding(.top, 18)
        .padding([.horizontal, .bottom], 20)
        .background(RecapPalette.card)
        .overlay { Rectangle().strokeBorder(RecapPalette.pink, lineWidth: 2.5) }
    }

    private func fact(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            RecapFittedText(text: title, size: 16)
            RecapText(text: value, size: 21, lineHeight: 1.2).foregroundStyle(RecapPalette.pink)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
