import SwiftUI

struct RecapBandleSlide: View {
    let bandle: KaraokeRecap.Bandle
    /// The try with the most wins, when there is a single one.
    let bestTry: Int?

    private var wins: Int { bandle.winsByTry.reduce(0, +) }
    private var missed: Int { max(0, bandle.played - wins) }

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top, .bottom)
            VStack(alignment: .leading, spacing: 0) {
                RecapText(text: String(localized: "Daily Bandle Challenge"), size: 22)
                    .foregroundStyle(RecapPalette.plum)
                    .recapRise()
                RecapFittedText(text: String(localized: "\(wins) songs\nsolved"), size: 58, lineHeight: 1.04, isDisplay: true)
                    .foregroundStyle(RecapPalette.pink)
                    .frame(maxWidth: 260, alignment: .leading)
                    .recapRise()
                VStack(alignment: .leading, spacing: 0) {
                    RecapText(text: String(localized: "You played \(bandle.played) days."), size: 20, lineHeight: 1.4)
                    if wins > 1, let bestTry {
                        RecapText(text: String(localized: "You solved most of them on try \(bestTry)."), size: 20, lineHeight: 1.4)
                    }
                }
                .foregroundStyle(RecapPalette.plum)
                .padding(.top, 10)
                .recapRise(0.25)
            }
            .frame(width: 368, alignment: .leading)
            .recapPlaced(.topLeading, x: 32, y: 90)

            tries
                .frame(width: 368)
                .recapPlaced(.topLeading, x: 32, y: 328)
                .recapRise(0.5)
            HStack(alignment: .top, spacing: 10) {
                fact(String(localized: "Win Rate"), (bandle.played > 0 ? Double(wins) / Double(bandle.played) : 0)
                    .formatted(.percent.precision(.fractionLength(0))))
                fact(String(localized: "Best streak"), String(localized: "\(bandle.bestStreak) days"))
                fact(String(localized: "First try"), String(localized: "\(bandle.winsByTry.first ?? 0) times"))
            }
            .frame(width: 368)
            .recapPlaced(.topLeading, x: 32, y: 562)
            .recapRise(0.8)
            RecapLedge(name: "evil-dance5", scale: 0.9)
                .recapPlaced(.topTrailing, x: 32, y: 124)
                .recapRise(0.5)
        }
    }

    /// How much of the song each try plays, then the games without a win.
    private var tries: some View {
        let largest = Double(max(1, missed, bandle.winsByTry.max() ?? 0))
        return VStack(spacing: 7) {
            ForEach(Array(zip([3, 6, 9, 15, 30, 60], bandle.winsByTry).enumerated()), id: \.offset) { index, entry in
                row(String(localized: "\(entry.0) sec"), entry.1, largest,
                    entry.1 > 0 && index + 1 == mostWinsTry ? RecapPalette.pink : RecapPalette.rose)
            }
            row(String(localized: "Missed", comment: "Karaoke Recap: Bandle games without a win."), missed, largest, RecapPalette.missed)
        }
    }

    private var mostWinsTry: Int? {
        bandle.winsByTry.max().flatMap(bandle.winsByTry.firstIndex(of:)).map { $0 + 1 }
    }

    private func row(_ label: String, _ count: Int, _ largest: Double, _ color: Color) -> some View {
        HStack(spacing: 0) {
            RecapFittedText(text: label, size: 17).frame(width: 82, alignment: .leading)
            Rectangle().fill(color).frame(width: 230 * Double(count) / largest)
            Spacer(minLength: 0)
            RecapText(text: count.formatted(), size: 17)
        }
        .foregroundStyle(RecapPalette.plum)
        .frame(height: 24)
        .accessibilityElement(children: .combine)
    }

    private func fact(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            RecapFittedText(text: title, size: 16).foregroundStyle(RecapPalette.plum)
            RecapFittedText(text: value, size: 28, lineHeight: 1.15).foregroundStyle(RecapPalette.pink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
