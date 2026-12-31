import SwiftUI

struct RecapStreakSlide: View {
    let story: RecapStory
    @Environment(\.locale) private var locale

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top)
            VStack(alignment: .leading, spacing: 16) {
                RecapFittedText(text: String(localized: "\(story.streakDays) days\nin a row"), size: 50, lineHeight: 1.05, isDisplay: true)
                    .foregroundStyle(RecapPalette.pink)
                    .frame(width: 240, height: 105, alignment: .topLeading)
                    .recapRise()
                RecapText(text: summary, size: 20, lineHeight: 1.4)
                    .foregroundStyle(RecapPalette.plum)
                    .recapRise(0.25)
            }
            .frame(width: 368, alignment: .leading)
            .recapPlaced(.topLeading, x: 32, y: 96)

            RecapCalendar(story: story)
                .recapPlaced(.topLeading, x: 24, y: 304)
                .recapRise(0.5)
            if story.hasDaySingers {
                RecapCalendarKey()
                    .frame(width: 384)
                    .recapPlaced(.topLeading, x: 24, y: 618)
                    .recapRise(0.8)
            }
            RecapLedge(name: "neuro-pat-evil", scale: 0.86)
                .recapPlaced(.topTrailing, x: 28, y: 98)
                .recapRise(0.5)
        }
    }

    private var summary: String {
        let start = RecapDay.text(story.recap.streakStart, locale: locale)
        guard story.streakDays > 1 else {
            return String(localized: "Your longest listening streak was on \(start).")
        }
        return String(localized: "Your longest listening streak ran from \(start) to \(RecapDay.text(story.recap.streakEnd, locale: locale)).")
    }
}

/// One row per month and one box per day, drawn in one pass: 365 views would
/// be laid out again for every frame of the entrance.
private struct RecapCalendar: View {
    let story: RecapStory
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityDifferentiateWithoutColor) private var showsPattern

    var body: some View {
        let marks = story.dayMarks
        VStack(alignment: .leading, spacing: 7) {
            ForEach(1 ... 12, id: \.self) { month in
                HStack(spacing: 2) {
                    RecapFittedText(text: name(of: month), size: 15, lineHeight: 1.2)
                        .foregroundStyle(RecapPalette.plum)
                        .frame(width: 34, alignment: .leading)
                    Canvas { context, _ in draw(month: month, marks: marks, in: &context) }
                        .frame(width: 348, height: 21)
                        .offset(y: 1.5)
                }
                .frame(height: 18)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Days you listened this year, colored by who you listened to the most, with your longest streak underlined")
        .accessibilityValue(summary(of: marks))
        .accessibilityAddTraits(.isImage)
    }

    private func draw(month: Int, marks: [String: RecapStory.DayMark], in context: inout GraphicsContext) {
        let year = story.recap.year
        for day in 1 ... max(1, RecapDay.dayCount(year: year, month: month)) {
            let key = RecapDay.key(year: year, month: month, day: day)
            guard key <= story.recap.lastDay else { return }
            let mark = marks[key] ?? .none
            let box = CGRect(x: CGFloat(day - 1) * 11.2, y: 1, width: 9.2, height: 16)
            mark.draw(in: box, showsPattern: showsPattern, context: context)
            if mark != .none, story.isInStreak(key) {
                context.fill(Path(CGRect(x: box.minX, y: box.maxY, width: box.width, height: 3)), with: .color(RecapPalette.plum))
            }
        }
    }

    /// "257 days, Neuro: 120 days, Evil: 90 days, …" for VoiceOver.
    private func summary(of marks: [String: RecapStory.DayMark]) -> String {
        var parts = [String(localized: "\(marks.count) days")]
        if story.hasDaySingers {
            parts += [("Neuro", RecapStory.DayMark.neuro), ("Evil", .evil), ("Neuro & Evil", .both)].map { name, mark in
                String(localized: "\(name): \(marks.values.count { $0 == mark }) days", comment: "VoiceOver, Karaoke Recap: a singer's name and their days.")
            }
        }
        return parts.formatted(.list(type: .and, width: .narrow).locale(locale))
    }

    private func name(of month: Int) -> String {
        var calendar = RecapDay.calendar
        calendar.locale = locale
        return calendar.shortStandaloneMonthSymbols[month - 1]
    }
}

private struct RecapCalendarKey: View {
    @Environment(\.accessibilityDifferentiateWithoutColor) private var showsPattern

    var body: some View {
        HStack(spacing: 0) {
            entry("Neuro", .neuro)
            Spacer(minLength: 0)
            entry("Evil", .evil)
            Spacer(minLength: 0)
            entry("Neuro & Evil", .both)
            Spacer(minLength: 0)
            HStack(spacing: 7) {
                Rectangle().fill(RecapPalette.plum).frame(width: 14, height: 4)
                RecapText(text: String(localized: "Streak"), size: 16).lineLimit(1)
            }
        }
        .foregroundStyle(RecapPalette.plum)
        .accessibilityHidden(true)
    }

    private func entry(_ name: String, _ mark: RecapStory.DayMark) -> some View {
        HStack(spacing: 7) {
            Canvas { context, size in
                mark.draw(in: CGRect(origin: .zero, size: size), showsPattern: showsPattern, context: context)
            }
            .frame(width: 14, height: 14)
            RecapText(text: name, size: 16).lineLimit(1)
        }
    }
}
