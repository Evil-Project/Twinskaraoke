import SwiftUI

/// The picture behind the last card.
struct RecapSiteEndArt: View {
    var body: some View {
        RecapPalette.share.overlay {
            if let art = RecapArt.image("key-art") {
                Image(uiImage: art).resizable().accessibilityHidden(true)
            }
        }
    }
}

/// The last card. Above the tap zones, so its buttons stay free.
struct RecapSiteEndCard: View {
    let recap: KaraokeSiteRecap
    let replay: () -> Void
    let openPersonalRecap: (() -> Void)?
    @Environment(\.recapMinimumTarget) private var minimumTarget

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .bottom, spacing: 0) {
                RecapSprite(name: "neuro-dance3", scale: 0.95).recapRise(0.5)
                RecapSprite(name: "evil-dance2", scale: 0.95).recapRise(0.8)
            }
            .padding(.leading, 8)
            .allowsHitTesting(false)
            card
        }
        .frame(width: 392)
        .recapPlaced(.bottom, y: 20)
        .recapRise()
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 14) {
            RecapSiteLogos(size: 48, spacing: 8)
            VStack(alignment: .leading, spacing: 2) {
                RecapFittedText(text: String(
                    localized: "Thank you for \(String(recap.year))",
                    comment: "The placeholder is a year."
                ), size: 32, lineHeight: 1.1, isDisplay: true)
                    .foregroundStyle(RecapPalette.pink)
                RecapFittedText(text: String(
                    localized: "from Neuro & Evil Karaoke Player",
                    comment: "Karaoke Recap: follows “Thank you for 2026”."
                ), size: 17, lineHeight: 1.4)
                RecapFittedText(text: RecapCredits.line, size: 15, lineHeight: 1.4).foregroundStyle(RecapPalette.control)
            }
            Grid(alignment: .topLeading, horizontalSpacing: 16, verticalSpacing: 10) {
                GridRow {
                    fact(String(
                        localized: "Time listened"), String(localized: "\(RecapNumber.whole(recap.hours)) hours",
                                                            comment: "A large number of hours of listening."
                    ))
                    fact(String(localized: "Plays", comment: "Karaoke Recap: a noun, how often covers were played."), recap.plays.formatted())
                }
                GridRow {
                    fact(String(localized: "Listeners"), recap.listeners.formatted())
                    fact(String(localized: "Countries"), recap.traffic.countries.formatted())
                }
                GridRow {
                    fact(String(localized: "Playlists"), recap.playlistCount.formatted())
                    fact(String(localized: "Artworks"), recap.artworkCount.formatted())
                }
            }
            actions
        }
        .foregroundStyle(RecapPalette.plum)
        .padding(.top, 18)
        .padding([.horizontal, .bottom], 20)
        .background(RecapPalette.card)
        .overlay { Rectangle().strokeBorder(RecapPalette.pink, lineWidth: 2.5) }
    }

    private var actions: some View {
        HStack(spacing: 10) {
            if let openPersonalRecap {
                Button(action: openPersonalRecap) {
                    RecapFittedText(text: String(localized: "See your recap"), size: 17)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: max(48, minimumTarget))
                        .background(RecapPalette.pink)
                        .contentShape(.rect)
                }
                .accessibilityIdentifier("Recap.OpenPersonal")
            }
            Button(action: replay) {
                RecapText(text: String(localized: "Replay"), size: 17)
                    .foregroundStyle(RecapPalette.control)
                    .padding(.horizontal, 18)
                    .frame(maxWidth: openPersonalRecap == nil ? .infinity : nil)
                    .frame(height: max(48, minimumTarget))
                    .overlay { Rectangle().strokeBorder(RecapPalette.pink, lineWidth: 2) }
                    .contentShape(.rect)
            }
            .accessibilityIdentifier("Recap.Replay")
        }
        .buttonStyle(PressableButtonStyle(scale: 0.98, dim: 0.9, haptic: .selection))
    }

    private func fact(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            RecapFittedText(text: title, size: 16)
            RecapFittedText(text: value, size: 21, lineHeight: 1.2).foregroundStyle(RecapPalette.pink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
