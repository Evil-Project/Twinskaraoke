import Foundation

/// Which twin a cover counts for. Covers with guests, such as "Evil & Cerber",
/// count for the twin who sings on them.
nonisolated enum RecapSinger: Equatable, Sendable {
    case neuro, evil, duet

    init(name: String) {
        if name.contains("Evil") {
            self = name.contains("Neuro") ? .duet : .evil
        } else {
            self = .neuro
        }
    }
}

nonisolated enum RecapSlide: Equatable, Sendable {
    case intro, minutes, team, topSong, topFive, hours, streak, bandle, badges, share
}

/// The facts each recap slide shows, worked out from the response by the
/// website's rules and kept apart from the views so they can be tested.
nonisolated struct RecapStory: Equatable, Sendable {
    let recap: KaraokeRecap
    /// `hourlyMinutes` moved from Eastern time to the listener's time zone.
    let hours: [Double]

    init(recap: KaraokeRecap, timeZone: TimeZone = .current, now: Date = .now) {
        self.recap = recap
        let eastern = TimeZone(identifier: "America/New_York") ?? timeZone
        let seconds = timeZone.secondsFromGMT(for: now) - eastern.secondsFromGMT(for: now)
        let shift = Int((Double(seconds) / 3600).rounded())
        let source = recap.hourlyMinutes
        hours = source.indices.map { source[Self.wrap($0 - shift, to: source.count)] }
    }

    var slides: [RecapSlide] {
        var slides: [RecapSlide] = [.intro, .minutes, .team, .topSong, .topFive, .hours, .streak]
        if let bandle = recap.bandle, bandle.played > 0, bandle.winsByTry.count == 6 { slides.append(.bandle) }
        if recap.badges?.isEmpty == false { slides.append(.badges) }
        return slides + [.share]
    }

    /// The first cover artist, but the pair is called "Twins".
    var teamName: String {
        let name = recap.coverArtists.first?.name ?? ""
        return name == "Neuro & Evil" ? "Twins" : name
    }

    /// How many more minutes the first cover artist has than the second.
    var teamLead: Int {
        guard let first = recap.coverArtists.first else { return 0 }
        return first.minutes - (recap.coverArtists.dropFirst().first?.minutes ?? 0)
    }

    // MARK: - Time of day

    enum Listener: Equatable { case nightOwl, earlyBird, daytime, evening }

    var peakHour: Int { Self.firstIndexOfMaximum(hours) }

    /// The first of the three hours in a row with the most listening.
    var favoriteStart: Int {
        Self.firstIndexOfMaximum(hours.indices.map(threeHours))
    }

    /// The end of those three hours.
    var favoriteEnd: Int { Self.wrap(favoriteStart + 3, to: 24) }

    /// The share of all listening inside those three hours, 0 to 100.
    var favoriteShare: Int {
        let total = hours.reduce(0, +)
        guard total > 0 else { return 0 }
        return Int((100 * threeHours(from: favoriteStart) / total).rounded())
    }

    var listener: Listener {
        switch Self.wrap(favoriteStart + 1, to: 24) {
        case 22..., ...4: .nightOwl
        case ...10: .earlyBird
        case ...16: .daytime
        default: .evening
        }
    }

    func isFavorite(hour: Int) -> Bool {
        Self.wrap(hour - favoriteStart, to: 24) < 3
    }

    private func threeHours(from start: Int) -> Double {
        (0 ..< 3).reduce(0) { $0 + hours[Self.wrap(start + $1, to: hours.count)] }
    }

    // MARK: - Streak

    var streakDays: Int {
        guard let start = RecapDay.date(recap.streakStart), let end = RecapDay.date(recap.streakEnd) else { return 0 }
        return Int((end.timeIntervalSince(start) / 86_400).rounded()) + 1
    }

    enum DayMark: Equatable { case none, active, neuro, evil, both }

    /// Who each active day belongs to, by day.
    var dayMarks: [String: DayMark] {
        let letters = Array(recap.daySingers ?? "")
        return Dictionary(recap.activeDays.enumerated().map { index, day in
            let mark: DayMark = switch letters.indices.contains(index) ? letters[index] : "O" {
            case "N": .neuro
            case "E": .evil
            case "B": .both
            default: .active
            }
            return (day, mark)
        }, uniquingKeysWith: { first, _ in first })
    }

    var hasDaySingers: Bool { recap.daySingers?.isEmpty == false }

    func isInStreak(_ day: String) -> Bool {
        // Plain yyyy-MM-dd days sort like dates.
        day >= recap.streakStart && day <= recap.streakEnd
    }

    // MARK: - Bandle

    /// The try with the most wins, 1 to 6, or nil when there is no single one.
    var bestBandleTry: Int? {
        guard let wins = recap.bandle?.winsByTry, let most = wins.max(), most > 0,
              wins.filter({ $0 == most }).count == 1
        else { return nil }
        return wins.firstIndex(of: most).map { $0 + 1 }
    }

    // MARK: - Helpers

    private static func wrap(_ value: Int, to count: Int) -> Int {
        ((value % count) + count) % count
    }

    private static func firstIndexOfMaximum(_ values: [Double]) -> Int {
        guard let maximum = values.max() else { return 0 }
        return values.firstIndex(of: maximum) ?? 0
    }
}

nonisolated extension KaraokeRecap.Badge {
    /// One to four, or nil for a rarity this version doesn't know, which then
    /// isn't named.
    var stars: Int? { (0 ... 3).contains(rarity) ? rarity + 1 : nil }

    /// Follows the app's picture host, for its mirror. The rest of the link
    /// stays: it asks for a still picture, and some badges are animated.
    var pictureURL: URL? {
        guard let imageUrl, var components = URLComponents(string: imageUrl) else { return nil }
        if components.host == "images.neurokaraoke.com" {
            components.host = URL(string: StorageHost.images)?.host()
        }
        return components.url
    }
}

/// The recap's days are plain days without a time zone, so all the math and
/// formatting stays in UTC.
nonisolated enum RecapDay {
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    static func date(_ day: String) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    static func key(year: Int, month: Int, day: Int) -> String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    static func dayCount(year: Int, month: Int) -> Int {
        guard let date = calendar.date(from: DateComponents(year: year, month: month)) else { return 0 }
        return calendar.range(of: .day, in: .month, for: date)?.count ?? 0
    }

    /// "August 3"
    static func text(_ day: String, locale: Locale) -> String {
        guard let date = date(day) else { return day }
        return date.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: .gmt).month(.wide).day())
    }

    /// "10 PM", or "22" where the clock runs to 24.
    static func text(hour: Int, locale: Locale) -> String {
        let date = Date(timeIntervalSince1970: Double(hour) * 3600)
        return date.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: .gmt).hour())
    }

    /// "3 days, 8 hours, 12 minutes"
    static func text(minutes: Int, locale: Locale) -> String {
        Duration.seconds(minutes * 60).formatted(
            .units(allowed: [.days, .hours, .minutes], width: .wide).locale(locale)
        )
    }
}
