import SwiftUI

struct RecapHoursSlide: View {
    let story: RecapStory
    @Environment(\.locale) private var locale

    var body: some View {
        ZStack {
            RecapPalette.night
            RecapLines(.top, .middle, .pink, .blue2).opacity(0.42)
            VStack(alignment: .leading, spacing: 18) {
                RecapFittedText(text: title, size: 54, lineHeight: 1.04, isDisplay: true)
                    .foregroundStyle(RecapPalette.nightText)
                    // Two full-size lines, so the text below stays clear of
                    // the dancer when a longer title is set smaller.
                    .frame(width: 250, height: 113, alignment: .topLeading)
                    .recapRise()
                RecapText(text: summary, size: 21, lineHeight: 1.45)
                    .foregroundStyle(.white)
                    .recapRise(0.25)
            }
            .frame(width: 368, alignment: .leading)
            .recapPlaced(.topLeading, x: 32, y: 96)

            VStack(spacing: 8) {
                bars
                HStack {
                    ForEach([0, 1, 2, 3, 4], id: \.self) { step in
                        RecapText(text: hour((12 + step * 6) % 24), size: 16).foregroundStyle(.white).fixedSize()
                        if step < 4 { Spacer(minLength: 0) }
                    }
                }
                .accessibilityHidden(true)
            }
            .frame(width: 368)
            .recapPlaced(.bottomLeading, x: 32, y: 100)
            .recapRise(0.5)

            RecapLedge(name: "evil-dance1", scale: 0.88, color: RecapPalette.nightLedge)
                .recapPlaced(.topTrailing, x: 28, y: 98)
                .recapRise(0.5)
            RecapSprite(name: "neuro-sleep", scale: 1.1)
                .recapPlaced(.bottomTrailing, x: 28)
                .recapRise(0.8)
        }
    }

    /// From noon to noon.
    private var bars: some View {
        let peak = max(story.hours.max() ?? 0, 1)
        return HStack(alignment: .bottom, spacing: 4) {
            ForEach(0 ..< 24, id: \.self) { step in
                let hour = (step + 12) % 24
                Rectangle()
                    .fill(story.isFavorite(hour: hour) ? RecapPalette.nightPeak : RecapPalette.nightBar)
                    .frame(height: 268 * story.hours[hour] / peak)
            }
        }
        .frame(height: 268, alignment: .bottom)
        .overlay(alignment: .bottom) {
            Rectangle().fill(RecapPalette.nightText).frame(height: 2).offset(y: 2)
        }
        .padding(.bottom, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Listening time by hour of the day, highest at \(hour(story.peakHour))"))
        .accessibilityAddTraits(.isImage)
    }

    private var title: String {
        switch story.listener {
        case .nightOwl: String(localized: "Certified\nnight owl")
        case .earlyBird: String(localized: "Certified\nearly bird")
        case .daytime: String(localized: "Daytime\nlistener")
        case .evening: String(localized: "Evening\nlistener")
        }
    }

    private var summary: String {
        let share = (Double(story.favoriteShare) / 100).formatted(.percent.precision(.fractionLength(0)).locale(locale))
        return String(
            localized: "\(share) of your listening time is between \(hour(story.favoriteStart)) and \(hour(story.favoriteEnd)), with a peak at \(hour(story.peakHour)).",
            comment: "Karaoke Recap: a percentage, then three times of day."
        )
    }

    private func hour(_ hour: Int) -> String { RecapDay.text(hour: hour, locale: locale) }
}

/// A dancer standing on a short shelf.
struct RecapLedge: View {
    let name: String
    let scale: CGFloat
    var color = RecapPalette.ledge

    var body: some View {
        RecapSprite(name: name, scale: scale)
            .padding(.bottom, 5)
            .overlay(alignment: .bottom) { Rectangle().fill(color).frame(height: 5) }
    }
}
