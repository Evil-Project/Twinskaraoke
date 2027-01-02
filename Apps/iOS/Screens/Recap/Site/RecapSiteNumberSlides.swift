import SwiftUI

struct RecapSiteHoursSlide: View {
    let recap: KaraokeSiteRecap

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top, .pink, .bottom)
            VStack(alignment: .leading, spacing: 0) {
                RecapFittedText(text: String(
                    localized: "In \(String(recap.year)), the player ran for",
                    comment: "Karaoke Recap. A year; a large number of hours follows on the next line."
                ), size: 24, lineHeight: 1.4)
                    .foregroundStyle(RecapPalette.plum)
                    .recapRise()
                ViewThatFits(in: .horizontal) {
                    ForEach([118.0, 104, 92, 80], id: \.self) { size in
                        RecapOutlinedText(text: RecapNumber.whole(recap.hours), size: size, lineWidth: 2.5, tracking: -2).fixedSize()
                    }
                }
                .padding(.vertical, 12)
                .recapRise(0.25)
                RecapFittedText(text: String(
                    localized: "hours",
                    comment: "Karaoke Recap: a noun, the unit under a large number."
                ), size: 50, lineHeight: 1, isDisplay: true)
                    .foregroundStyle(RecapPalette.pink)
                    .recapRise(0.25)
                RecapText(
                    text: String(
                        localized: "That’s about \(RecapSiteStory.years(recap.hours)) years of music, over \(recap.plays.formatted()) plays.",
                        comment: "Karaoke Recap: a number of years, then how often covers were played."
                    ),
                    size: 21, lineHeight: 1.4
                )
                .foregroundStyle(RecapPalette.plum)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 18)
                .recapRise(0.5)
            }
            .frame(width: 368, alignment: .leading)
            .recapPlaced(.topLeading, x: 32, y: 112)
            RecapSprite(name: "evil-sing", scale: 0.95).recapPlaced(.bottomTrailing, x: 116, y: 150).recapRise(0.8)
            RecapSprite(name: "neuro-sing", scale: 0.95).recapPlaced(.bottomTrailing, x: 10, y: 150).recapRise(0.5)
        }
    }
}

struct RecapSiteListenersSlide: View {
    let recap: KaraokeSiteRecap

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top, .bottom)
            RecapSiteBigTitle(
                title: String(
                    localized: "\(recap.listeners.formatted())\nlisteners",
                    comment: "Karaoke Recap: a large number, and what it counts on the next line."
                ),
                text: String(localized: "\((recap.plays / max(1, recap.listeners)).formatted()) covers each, on average.")
            )
            RecapSiteBars(
                title: String(localized: "Most played genres"),
                rows: recap.genres.map { .init(name: $0.name, value: $0.count, label: RecapNumber.short($0.count)) }
            )
            RecapLedge(name: "neuro-pat-evil", scale: 0.86).recapPlaced(.topTrailing, x: 26, y: 98).recapRise(0.5)
        }
    }
}

struct RecapSiteCountriesSlide: View {
    let traffic: KaraokeSiteRecap.Traffic

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top, .bottom)
            RecapSiteBigTitle(
                title: String(
                    localized: "\(traffic.countries.formatted())\ncountries",
                    comment: "Karaoke Recap: a large number, and what it counts on the next line."
                ),
                text: String(localized: "and regions.", comment: "Karaoke Recap: follows “198 countries”.")
            )
            RecapSiteBars(
                title: String(localized: "Most traffic from", comment: "Karaoke Recap: a list of countries follows."),
                rows: traffic.topCountries.map {
                    .init(name: $0.name, value: $0.requests, label: RecapNumber.percent(RecapSiteStory.percent($0.requests, of: traffic.requests)))
                }
            )
            RecapSprite(name: "neuro-jet", scale: 0.44).recapPlaced(.topTrailing, x: 6, y: 84).recapRise(0.5)
        }
    }
}

struct RecapSiteTrafficSlide: View {
    let traffic: KaraokeSiteRecap.Traffic

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top)
            line(String(
                localized: "\(traffic.requests.formatted(.number.notation(.compactName).precision(.significantDigits(3))))\nrequests",
                comment: "Karaoke Recap: a large number such as 338M, and what it counts on the next line."
            ),
            size: 50, top: 92, delay: 0)
            line(String(
                localized: "\(RecapNumber.whole(traffic.bytes / 1e12)) terabytes\nstreamed",
                comment: "Karaoke Recap: a large number."
            ), size: 44, top: 210, delay: 0.25)
            VStack(alignment: .leading, spacing: 0) {
                RecapText(text: traffic.threats.formatted(), size: 76, lineHeight: 1).foregroundStyle(RecapPalette.pink)
                RecapFittedText(text: String(
                    localized: "outside threats",
                    comment: "Karaoke Recap: attacks on the website. A large number comes before it."
                ), size: 46, lineHeight: 1.1, isDisplay: true)
                    .foregroundStyle(RecapPalette.pink)
                RecapFittedText(text: String(
                    localized: "stopped by Neuro and Evil.",
                    comment: "Karaoke Recap: follows “outside threats”."
                ), size: 24, lineHeight: 1.4)
                    .foregroundStyle(RecapPalette.plum)
                    .padding(.top, 4)
            }
            .frame(width: 368, alignment: .leading)
            .recapPlaced(.topLeading, x: 32, y: 322)
            .recapRise(0.5)
            RecapSprite(name: "evil-melee", scale: 1.22).recapPlaced(.topLeading, x: 4, y: 500).recapRise(0.8)
            RecapSprite(name: "neuro-melee", scale: 1.22)
                .scaleEffect(x: -1)
                .recapPlaced(.topTrailing, x: 4, y: 502)
                .recapRise(0.8)
        }
    }

    private func line(_ text: String, size: CGFloat, top: CGFloat, delay: TimeInterval) -> some View {
        RecapFittedText(text: text, size: size, lineHeight: 1.06, isDisplay: true)
            .foregroundStyle(RecapPalette.pink)
            .frame(width: 368, alignment: .leading)
            .recapPlaced(.topLeading, x: 32, y: top)
            .recapRise(delay)
    }
}
