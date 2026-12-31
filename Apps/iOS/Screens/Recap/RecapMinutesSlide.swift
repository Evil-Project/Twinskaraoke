import SwiftUI

struct RecapMinutesSlide: View {
    let recap: KaraokeRecap
    @Environment(\.locale) private var locale

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top, .blue, .blue2, .bottom)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 14) {
                    RecapAvatar(url: recap.avatarUrl, size: 76)
                    VStack(alignment: .leading, spacing: 0) {
                        RecapText(text: recap.username, size: 28)
                            .foregroundStyle(RecapPalette.pink)
                            .lineLimit(1)
                        RecapText(text: introduction, size: 20)
                    }
                }
                .padding(.bottom, 24)
                .recapRise()
                VStack(alignment: .leading, spacing: 10) {
                    RecapOutlinedText(text: number, size: numberSize, lineWidth: 2.5, tracking: -2)
                    RecapText(text: unit,
                              size: 50, lineHeight: 1, isDisplay: true)
                        .foregroundStyle(RecapPalette.pink)
                }
                .accessibilityElement(children: .combine)
                .recapRise(0.25)
                VStack(alignment: .leading, spacing: 0) {
                    RecapText(
                        text: String(localized: "That’s \(RecapDay.text(minutes: recap.minutesListened, locale: locale)) of listening time."),
                        size: 21, lineHeight: 1.35
                    )
                    RecapText(text: String(localized: "Across \(recap.plays) plays."), size: 21, lineHeight: 1.35)
                }
                .frame(maxWidth: 350, alignment: .leading)
                .padding(.top, 14)
                .recapRise(0.5)
            }
            .foregroundStyle(RecapPalette.plum)
            .frame(width: 368, alignment: .leading)
            .recapPlaced(.topLeading, x: 32, y: 104)

            RecapSprite(name: "evil-sing", scale: 0.95).recapPlaced(.bottomTrailing, x: 116, y: 150).recapRise(0.8)
            RecapSprite(name: "neuro-sing", scale: 0.95).recapPlaced(.bottomTrailing, x: 10, y: 150).recapRise(0.5)
        }
    }

    private var unit: String {
        recap.minutesListened == 1
            ? String(localized: "minute", comment: "Karaoke Recap: the unit under a big 1.")
            : String(localized: "minutes", comment: "Karaoke Recap: the unit under a big number.")
    }

    private var number: String { recap.minutesListened.formatted(.number.locale(locale)) }

    private var numberSize: CGFloat {
        switch number.count {
        case ...5: 196
        case 6: 160
        default: 128
        }
    }

    private var introduction: String {
        recap.year == Calendar.current.component(.year, from: .now)
            ? String(localized: "This year you listened for")
            : String(localized: "In \(String(recap.year)) you listened for", comment: "Karaoke Recap. The placeholder is a year.")
    }
}
