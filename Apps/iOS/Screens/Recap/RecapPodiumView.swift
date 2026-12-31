import SwiftUI

struct RecapPodiumView: View {
    let podium: RecapPodium
    let share: Int
    /// Listed on the "Other" block.
    let others: [KaraokeRecap.CoverArtist]

    var body: some View {
        VStack(spacing: podium.sits ? -20 : -1) {
            RecapSprite(name: podium.dancer, scale: podium.dancerScale).zIndex(1)
            block
                .frame(width: isOther ? 162 : 108, height: podium.height, alignment: .top)
                .background(fill)
                .overlay { Rectangle().strokeBorder(RecapPalette.pink, lineWidth: 2.5) }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var block: some View {
        if isOther {
            VStack(spacing: 0) {
                HStack {
                    RecapText(text: String(localized: "Other", comment: "Karaoke Recap: all other cover artists together."), size: 17, lineHeight: 1.15)
                    Spacer(minLength: 0)
                    percentage(size: 22)
                }
                .frame(height: 28)
                RecapOtherArtists(artists: others, rowLimit: Int((podium.height - 46) / 16))
            }
            .foregroundStyle(RecapPalette.plum)
            .padding(.horizontal, 8.5)
            .padding(.top, 9.5)
        } else {
            VStack(spacing: 2) {
                percentage(size: 40)
                RecapFittedText(text: podium.name, size: 17, lineHeight: 1.15)
                RecapText(text: String(localized: "\(podium.minutes) min"), size: 16)
            }
            .foregroundStyle(podium.kind == .artist(.evil) ? .white : RecapPalette.plum)
            .padding(.horizontal, 6.5)
            .padding(.top, podium.sits ? 36.5 : 16.5)
        }
    }

    private func percentage(size: CGFloat) -> some View {
        let value = (Double(max(share, 1)) / 100).formatted(.percent.precision(.fractionLength(0)))
        return RecapFittedText(text: share >= 1 ? value : "<\(value)", size: size, lineHeight: 1.1, isDisplay: true)
    }

    private var isOther: Bool { podium.kind == .other }

    private var fill: Color {
        switch podium.kind {
        case .artist(.neuro): RecapPalette.podiumNeuro
        case .artist(.evil): RecapPalette.night
        case .artist(.duet): RecapPalette.podiumDuet
        case .other: RecapPalette.podiumOther
        }
    }
}

/// Everyone in "Other", as many as fit on the block.
private struct RecapOtherArtists: View {
    let artists: [KaraokeRecap.CoverArtist]
    let rowLimit: Int

    var body: some View {
        let shown = artists.count <= rowLimit ? artists.count : max(0, rowLimit - 1)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(artists.prefix(shown), id: \.name) { artist in
                HStack(spacing: 4) {
                    RecapText(text: artist.name, size: 12, lineHeight: 16 / 12).lineLimit(1)
                    Spacer(minLength: 0)
                    RecapText(text: String(localized: "\(artist.minutes) min"), size: 11, lineHeight: 16 / 11).fixedSize()
                }
                .frame(height: 16)
            }
            if shown < artists.count {
                RecapText(text: String(localized: "+\(artists.count - shown) more", comment: "Karaoke Recap: cover artists that didn't fit in the list."),
                          size: 12, lineHeight: 16 / 12)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
