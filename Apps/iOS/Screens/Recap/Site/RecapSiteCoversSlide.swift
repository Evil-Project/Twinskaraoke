import SwiftUI

struct RecapSiteCoversSlide: View {
    let story: RecapSiteStory

    private var covers: [KaraokeSiteRecap.Count] { story.recap.covers }

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top, .bottom)
            RecapSiteBigTitle(
                title: String(
                    localized: "\(story.coverCount.formatted())\ncovers",
                    comment: "Karaoke Recap: a large number, and what it counts on the next line."
                ),
                text: String(
                    localized: "sung by Neuro and Evil in \(String(story.recap.year)).",
                    comment: "Karaoke Recap: follows “395 covers”. The placeholder is a year."
                )
            )
            bar
                .frame(width: 368, height: 56)
                .overlay { Rectangle().strokeBorder(RecapPalette.pink, lineWidth: 2.5) }
                .recapPlaced(.topLeading, x: 32, y: 296)
                .recapRise(0.25)
                .accessibilityHidden(true)
            VStack(spacing: 10) {
                ForEach(covers.enumerated(), id: \.offset) { index, cover in
                    HStack(spacing: 12) {
                        Rectangle().fill(color(of: cover.name, at: index)).frame(width: 18, height: 18)
                        RecapText(text: cover.name, size: 21).lineLimit(1)
                        Spacer(minLength: 0)
                        RecapText(text: cover.count.formatted(), size: 26).foregroundStyle(RecapPalette.pink)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .foregroundStyle(RecapPalette.plum)
            .frame(width: 368)
            .recapPlaced(.topLeading, x: 32, y: 372)
            .recapRise(0.5)
            RecapLedge(name: "neuro-wink-loop", scale: 0.88).recapPlaced(.topTrailing, x: 26, y: 98).recapRise(0.5)
        }
    }

    /// Every singer stays visible, also with a single cover.
    private var bar: some View {
        let parts = covers.map { Double(max($0.count, 4)) }
        let total = max(1, parts.reduce(0, +))
        return HStack(spacing: 0) {
            ForEach(parts.enumerated(), id: \.offset) { index, part in
                color(of: covers[index].name, at: index).frame(width: 368 * part / total)
            }
        }
    }

    private func color(of singer: String, at index: Int) -> Color {
        switch singer {
        case "Neuro": RecapPalette.neuro
        case "Evil": RecapPalette.evil
        case "Neuro & Evil": RecapPalette.both
        default: index.isMultiple(of: 2) ? RecapPalette.vedal : RecapPalette.guest
        }
    }
}
