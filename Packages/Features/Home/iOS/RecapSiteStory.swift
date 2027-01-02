import Foundation

nonisolated enum RecapSiteSlide: Equatable, Sendable {
    case hours, radio, listeners, countries, onRepeat, topFive, traffic, covers
    case artworks, soundbites, channels, quotes, playlists, apps, end
}

/// The website's recap as slides, by the website's rules.
nonisolated struct RecapSiteStory: Equatable, Sendable {
    let recap: KaraokeSiteRecap

    /// Without the slides there is nothing to show on.
    var slides: [RecapSiteSlide] {
        let all: [RecapSiteSlide] = [
            .hours, .radio, .listeners, .countries, .onRepeat, .topFive, .traffic, .covers,
            .artworks, .soundbites, .channels, .quotes, .playlists, .apps, .end,
        ]
        return all.filter { slide in
            switch slide {
            case .radio: recap.radio != nil
            case .artworks: !recap.artworks.isEmpty
            case .soundbites: !recap.soundbites.isEmpty
            case .quotes: !recap.quotes.isEmpty
            default: true
            }
        }
    }

    func duration(of slide: RecapSiteSlide) -> TimeInterval {
        switch slide {
        case .artworks: 60 // long enough for every artist to come past
        case .soundbites: 5 + 0.5 * Double(recap.soundbites.count)
        case .channels: 12
        // Only for the bar: the videos decide when this slide is over.
        case .quotes: recap.quotes.reduce(4) { $0 + $1.seconds + 0.8 }
        case .radio, .playlists, .apps: 10
        default: 7
        }
    }

    func plays(of singer: String) -> Int {
        recap.singers.first { $0.name == singer }?.count ?? 0
    }

    /// The share of all plays, 0 to 100.
    func share(of plays: Int) -> Int {
        Self.percent(plays, of: recap.plays)
    }

    /// Covers with guests: everything but Neuro, Evil and the two together.
    var guestShare: Int {
        share(of: recap.plays - plays(of: "Neuro") - plays(of: "Evil") - plays(of: "Neuro & Evil"))
    }

    func podiumHeight(plays count: Int) -> Double {
        max(118, 268 * Double(count) / Double(max(1, plays(of: "Evil"), plays(of: "Neuro"))))
    }

    var coverCount: Int { recap.covers.reduce(0) { $0 + $1.count } }

    static func percent(_ part: Int, of whole: Int) -> Int {
        Int((100 * Double(part) / Double(max(1, whole))).rounded())
    }

    /// Hours of music in years, as the website rounds them.
    static func years(_ hours: Double) -> Int { Int((hours / 8766).rounded()) }

    // MARK: - Music

    /// Neuro, Evil, Evil and the twins.
    static let songs = [
        "412ead73-c86c-4528-a22d-838915bbf351", "8df111f3-799c-4e1a-b0b8-6d26ae8e9e13",
        "73898840-4f3c-450d-835b-2ce144034a7c", "6c62176c-8933-41b6-b739-348b80cfcb0c",
    ].compactMap { URL(string: "https://storage.neurokaraoke.com/user-audio/\($0).m4a") }

    /// Each website theme starts with its own song, Evil with either of hers.
    static func firstSong(theme: String, pickSecond: Bool = .random()) -> Int {
        switch theme {
        case AppearanceMode.evil.rawValue: pickSecond ? 2 : 1
        case AppearanceMode.smocus.rawValue: 3
        default: 0
        }
    }

    /// The music steps back while someone talks.
    static func musicLevel(during slide: RecapSiteSlide?) -> Double {
        switch slide {
        case .soundbites: 0.13
        case .quotes: 0.05
        default: 0.45
        }
    }
}
