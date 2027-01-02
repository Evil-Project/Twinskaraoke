import SwiftUI

struct RecapSiteRadioSlide: View {
    let radio: KaraokeSiteRecap.Radio
    @Environment(\.locale) private var locale

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top)
            VStack(alignment: .leading, spacing: 0) {
                RecapFittedText(text: String(
                    localized: "People listened to \("Neuro 21") for around",
                    comment: "Karaoke Recap. The placeholder is the radio station's name; a number of hours follows on the next line."
                ), size: 20, lineHeight: 1.4)
                    .foregroundStyle(RecapPalette.plum)
                    .recapRise()
                RecapFittedText(text: String(
                    localized: "\(RecapNumber.whole(radio.hours)) hours",
                    comment: "A large number of hours of listening."
                ), size: 54, lineHeight: 1.08, isDisplay: true)
                    .foregroundStyle(RecapPalette.pink)
                    .recapRise(0.25)
                RecapFittedText(
                    text: String(
                        localized: "That’s \(RecapSiteStory.years(radio.hours)) years, all since \(RecapDay.text(radio.onAirSince, locale: locale)).",
                        comment: "Karaoke Recap: a number of years, then a date such as February 6."
                    ),
                    size: 20, lineHeight: 1.4
                )
                .foregroundStyle(RecapPalette.plum)
                .padding(.top, 4)
                .recapRise(0.25)
            }
            .frame(width: 368, alignment: .leading)
            .recapPlaced(.topLeading, x: 32, y: 84)
            RecapSprite(name: "neuro-listen", scale: 0.94).recapPlaced(.topLeading, x: 242, y: 196).recapRise(0.5)
            RecapSprite(name: "evil-listen", scale: 0.94).recapPlaced(.topLeading, x: 316, y: 197).recapRise(0.5)
            RecapRadioBox(radio: radio).recapPlaced(.topLeading, x: 32, y: 279).recapRise(0.25)
            facts.recapPlaced(.topLeading, x: 32, y: 484).recapRise(0.5)
            HStack(spacing: 8) {
                RecapFittedText(text: String(
                    localized: "Top request: \(radio.mostRequested)",
                    comment: "Karaoke Recap. The placeholder is a song title."
                ), size: 14, lineHeight: 1.3)
                Spacer(minLength: 0)
                RecapText(text: String(
                    localized: "Art: \("eenightlamp")",
                    comment: "Karaoke Recap: a picture credit. The placeholder is an artist's name."
                ), size: 14, lineHeight: 1.3).fixedSize()
            }
            .foregroundStyle(RecapPalette.control)
            .frame(width: 368)
            .recapPlaced(.topLeading, x: 32, y: 645)
            .recapRise(0.8)
        }
    }

    private var facts: some View {
        VStack(spacing: 0) {
            fact(String(localized: "Listening at any moment", comment: "Karaoke Recap: average number of radio listeners."), radio.averageListeners.formatted())
            fact(String(
                localized: "Most at once, on \(RecapDay.text(radio.mostListenersOn, locale: locale))",
                comment: "Karaoke Recap: most radio listeners at the same time. The placeholder is a date."
            ), radio.mostListeners.formatted())
            fact(String(localized: "Songs played"), "~\(radio.songsPlayed.formatted())")
            fact(String(localized: "Songs requested"), "~\(radio.songsRequested.formatted())")
        }
        .frame(width: 368)
    }

    private func fact(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            RecapFittedText(text: title, size: 18, lineHeight: 1.39).foregroundStyle(RecapPalette.plum)
            Spacer(minLength: 8)
            RecapText(text: value, size: 24, lineHeight: 1.04).foregroundStyle(RecapPalette.pink).fixedSize()
        }
        .frame(height: 35)
        .padding(.bottom, 2)
        .overlay(alignment: .bottom) { RecapPalette.barMuted.frame(height: 2) }
        .accessibilityElement(children: .combine)
    }
}

/// A radio with the station's record on it and its listeners on the display.
private struct RecapRadioBox: View {
    let radio: KaraokeSiteRecap.Radio
    @Environment(\.locale) private var locale
    @Environment(\.appReduceMotion) private var reduceMotion
    @State private var hasGrown = false

    var body: some View {
        RoundedRectangle(cornerRadius: 16)
            .fill(RecapPalette.window)
            .strokeBorder(RecapPalette.pink, lineWidth: 3)
            .overlay(alignment: .topLeading) {
                RecapClock { elapsed in
                    RecapSitePicture(name: "site-radio-disc").rotationEffect(.degrees(elapsed / 7 * 360))
                }
                .frame(width: 216, height: 216)
                .overlay { shine }
                .offset(x: -8, y: -33)
                .accessibilityElement()
                .accessibilityLabel("A spinning record with art of Neuro wearing headphones")
                .accessibilityAddTraits(.isImage)
            }
            .overlay(alignment: .topLeading) {
                RecapText(text: "Neuro 21\nStation", size: 18, lineHeight: 1.11)
                    .foregroundStyle(RecapPalette.control)
                    .offset(x: 222, y: 8)
            }
            .overlay(alignment: .bottomTrailing) { screen.padding(.trailing, 10).padding(.bottom, 12) }
            .frame(width: 368, height: 196)
    }

    private var shine: some View {
        Circle().fill(AngularGradient(stops: [
            .init(color: .clear, location: 0), .init(color: .clear, location: 0.08), .init(color: .white.opacity(0.2), location: 0.13),
            .init(color: .clear, location: 0.18), .init(color: .clear, location: 0.58), .init(color: .white.opacity(0.2), location: 0.63),
            .init(color: .clear, location: 0.68), .init(color: .clear, location: 1),
        ], center: .center, angle: .degrees(-70)))
    }

    private var busiest: Double { max(1, radio.listenersByHour.max() ?? 1) }

    private var screen: some View {
        VStack(alignment: .leading, spacing: 0) {
            RecapFittedText(text: String(localized: "Listeners by hour"), size: 14, lineHeight: 1.29)
            HStack(alignment: .bottom, spacing: 1) {
                ForEach(radio.listenersByHour.enumerated(), id: \.offset) { hour, listeners in
                    Rectangle()
                        .fill(listeners == busiest ? RecapPalette.radioPeak : RecapPalette.radioBar)
                        .frame(height: 62 * listeners / busiest)
                        .scaleEffect(y: hasGrown || reduceMotion ? 1 : 0, anchor: .bottom)
                        .animation(reduceMotion ? nil : AppMotion.gentle.delay(Double(hour) * 0.04), value: hasGrown)
                }
            }
            .frame(height: 64, alignment: .bottom)
            .overlay(alignment: .bottom) { RecapPalette.blush.frame(height: 2) }
            .padding(.vertical, 4)
            HStack {
                RecapText(text: RecapDay.text(hour: 0, locale: locale), size: 12, lineHeight: 1.33)
                Spacer(minLength: 0)
                RecapText(text: RecapDay.text(hour: 12, locale: locale), size: 12, lineHeight: 1.33)
                Spacer(minLength: 0)
                RecapText(text: "ET", size: 12, lineHeight: 1.33)
            }
            .lineLimit(1)
        }
        .foregroundStyle(RecapPalette.blush)
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .frame(width: 140, height: 126)
        .background(RecapPalette.plum, in: .rect(cornerRadius: 8))
        .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(RecapPalette.pink, lineWidth: 3) }
        .onAppear { hasGrown = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Average radio listeners for each hour of the day, Eastern time. The busiest hour has \(RecapNumber.whole(busiest))."))
        .accessibilityAddTraits(.isImage)
    }
}
