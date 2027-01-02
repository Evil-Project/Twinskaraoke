import SwiftUI

struct RecapSiteOnRepeatSlide: View {
    let story: RecapSiteStory

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top, .middle, .pink)
            VStack(alignment: .leading, spacing: 6) {
                RecapFittedText(text: String(
                    localized: "Neuro & Evil\non repeat",
                    comment: "Karaoke Recap: title over how often each singer was played."
                ), size: 54, lineHeight: 1.05, isDisplay: true)
                    .foregroundStyle(RecapPalette.pink)
                    .recapRise()
                RecapText(
                    text: String(
                        localized: "Both were played almost equally. Covers with guests got \(RecapNumber.percent(story.guestShare)).",
                        comment: "Karaoke Recap: the placeholder is a percentage of all plays."
                    ),
                    size: 20, lineHeight: 1.4
                )
                .foregroundStyle(RecapPalette.plum)
                .fixedSize(horizontal: false, vertical: true)
                .recapRise(0.25)
            }
            .frame(width: 368, alignment: .leading)
            .recapPlaced(.topLeading, x: 32, y: 90)
            HStack(alignment: .bottom, spacing: 9) {
                podium("Neuro", dancer: "neuro-dance3", scale: 1.1, fill: RecapPalette.podiumNeuro, delay: 0.5)
                podium("Neuro & Evil", dancer: RecapDancer.duo, scale: 0.66, fill: RecapPalette.podiumOther, delay: 0.8)
                podium("Evil", dancer: "evil-dance3", scale: 1.1, fill: RecapPalette.night, text: .white, delay: 0.5)
            }
            .recapPlaced(.bottom, y: 98)
        }
    }

    private func podium(_ singer: String, dancer: String, scale: CGFloat, fill: Color, text: Color = RecapPalette.plum, delay: TimeInterval) -> some View {
        let plays = story.plays(of: singer)
        return VStack(spacing: -1) {
            RecapSprite(name: dancer, scale: scale).zIndex(1)
            VStack(spacing: 2) {
                RecapText(text: RecapNumber.percent(story.share(of: plays)), size: 40, lineHeight: 1.1)
                RecapText(text: singer, size: 17, lineHeight: 1.15)
                RecapFittedText(text: String(
                    localized: "\(RecapNumber.short(plays)) plays",
                    comment: "How often covers were played. The placeholder is a short number such as 3.2M."
                ), size: 16, lineHeight: 1.15)
            }
            .foregroundStyle(text)
            .padding(.top, 12)
            .frame(width: 122, height: story.podiumHeight(plays: plays), alignment: .top)
            .background(fill)
            .overlay { Rectangle().strokeBorder(RecapPalette.pink, lineWidth: 2.5) }
        }
        .accessibilityElement(children: .combine)
        .recapRise(delay)
    }
}
