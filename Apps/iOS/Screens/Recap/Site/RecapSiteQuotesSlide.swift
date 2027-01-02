import SwiftUI

struct RecapSiteQuotesSlide: View {
    let recap: KaraokeSiteRecap
    let player: RecapQuotePlayer

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top)
            RecapSiteTitle(
                title: String(localized: "Top quotes of \(String(recap.year))", comment: "The placeholder is a year."),
                text: String(localized: "by upvotes.", comment: "Karaoke Recap: follows “Top quotes of 2026”.")
            )
            RecapVideoLayer(player: player.player)
                .background(RecapPalette.videoFrame)
                .frame(width: 384, height: 218)
                .overlay { Rectangle().strokeBorder(RecapPalette.pink, lineWidth: 3) }
                .recapPlaced(.topLeading, x: 24, y: 166)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            if recap.quotes.indices.contains(player.index) {
                RecapQuote(quote: recap.quotes[player.index]).id(player.index)
            }
            RecapSiteCredit(
                faces: [.init(id: "czadymny", url: recap.avatars["czadymny"])],
                text: String(
                    localized: "\("Czadymny") reviewed all the quote submissions and created them on the site.",
                    comment: "Karaoke Recap credits. The placeholder is a person's name."
                ),
                names: ["Czadymny"]
            )
        }
    }
}

private struct RecapQuote: View {
    let quote: KaraokeSiteRecap.Quote
    @Environment(\.locale) private var locale
    @Environment(\.appReduceMotion) private var reduceMotion
    @State private var hasPopped = false

    var body: some View {
        ZStack {
            VStack(alignment: .leading, spacing: 10) {
                RecapText(text: "“\(quote.text)”", size: size, lineHeight: 1.25)
                    .foregroundStyle(RecapPalette.plum)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 0) {
                    RecapText(text: source, size: 16, lineHeight: 1.35)
                    if let submitter = quote.submitter {
                        RecapText(text: String(
                            localized: "Submitted by \(submitter)",
                            comment: "Karaoke Recap. The placeholder is a username."
                        ), size: 16, lineHeight: 1.35)
                    }
                }
                .foregroundStyle(RecapPalette.control)
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(width: 244, height: 200, alignment: .leading)
            .scaleEffect(hasPopped || reduceMotion ? 1 : 0.85)
            .opacity(hasPopped || reduceMotion ? 1 : 0)
            .recapPlaced(.topLeading, x: 32, y: 400)
            .accessibilityElement(children: .combine)
            if quote.evil {
                RecapSprite(name: "evil-idle", scale: 1.05).recapPlaced(.topTrailing, y: 476)
            } else {
                RecapSprite(name: "neuro-idle-loop", scale: 1.2).recapPlaced(.topTrailing, x: 20, y: 458)
            }
        }
        .allowsHitTesting(false)
        .onAppear { withAnimation(AppMotion.playful) { hasPopped = true } }
    }

    private var size: CGFloat { quote.text.count > 80 ? 18 : quote.text.count > 50 ? 21 : 26 }

    private var source: String {
        String(
            localized: "\(quote.evil ? "Evil" : "Neuro"), \(RecapDay.text(quote.date, locale: locale)) · \(quote.upvotes.formatted()) upvotes",
            comment: "Karaoke Recap: who said a quote, on which day, and how many votes it got."
        )
    }
}
