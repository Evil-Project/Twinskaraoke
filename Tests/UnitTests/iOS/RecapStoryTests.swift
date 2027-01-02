import CoreText
import Foundation
import Testing
@testable import Twinskaraoke

@MainActor
@Suite("Recap story")
struct RecapStoryTests {
    /// Winter, so New York is five hours behind UTC.
    private let winter = Date(timeIntervalSince1970: 1_798_700_000)

    private func zone(_ identifier: String) throws -> TimeZone {
        try #require(TimeZone(identifier: identifier))
    }

    @Test("Unknown and missing fields don't break decoding")
    func decoding() throws {
        let recap = try JSONDecoder().decode(KaraokeRecap.self, from: RecapFixtures.json(bandle: "null"))
        #expect(recap.isPlayable)
        #expect(recap.bandle == nil)
        #expect(recap.avatarUrl == nil)
        #expect(!RecapStory(recap: recap).slides.contains(.bandle))
        #expect(try RecapStory(recap: RecapFixtures.recap()).slides.contains(.bandle))
        #expect(recap.shareURL?.absoluteString == "https://neurokaraoke.com/recap/abc123")
    }

    @Test("The badges slide comes before the share card, and only with badges")
    func badges() throws {
        let some = #"[{"name":"Hidden","rarity":3,"requirement":null,"imageUrl":null},{"name":"B","rarity":0,"requirement":"Do it","imageUrl":"https://example.org/b"}]"#
        let recap = try JSONDecoder().decode(KaraokeRecap.self, from: RecapFixtures.json(badges: some))
        #expect(recap.badges?.first?.requirement == nil && recap.badges?.last?.rarity == 0)
        #expect(RecapStory(recap: recap).slides.suffix(2) == [.badges, .share])
        for json in [RecapFixtures.json(), RecapFixtures.json(badges: "[]"), RecapFixtures.json(badges: "null")] {
            let recap = try JSONDecoder().decode(KaraokeRecap.self, from: json)
            #expect(!RecapStory(recap: recap).slides.contains(.badges))
        }
    }

    @Test("A rarity the app doesn't know isn't named", arguments: [(-1, nil), (0, 1), (3, 4), (4, nil)] as [(Int, Int?)])
    func rarity(value: Int, stars: Int?) {
        #expect(KaraokeRecap.Badge(name: "A", rarity: value, requirement: nil, imageUrl: nil).stars == stars)
    }

    @Test("Badge pictures come from the app's picture host and stay still")
    func badgePictures() {
        func picture(_ url: String?) -> URL? {
            KaraokeRecap.Badge(name: "A", rarity: 0, requirement: nil, imageUrl: url).pictureURL
        }
        let path = "/account/some-id/width=400,quality=85,fit=scale-down,anim=false"
        #expect(picture("https://images.neurokaraoke.com" + path)?.absoluteString == StorageHost.images + path)
        #expect(picture("https://example.org/b.png")?.absoluteString == "https://example.org/b.png")
        #expect(picture(nil) == nil)
    }

    @Test("Every badge fits on the wall without leaving it", arguments: [0, 1, 5, 6, 16, 17, 60])
    func badgeWall(count: Int) {
        let wall = RecapBadgeWall(count: count)
        #expect(wall.places.count == count)
        for place in wall.places {
            #expect(place.x >= 23.9 && place.x + wall.size <= 408.1)
            #expect(place.y >= 253.9 && place.y + wall.size <= 672.1)
            #expect((1 ... 3).contains(place.part))
            // Turned, its corners reach a little further, but stay on the card
            // and above the logo.
            let angle = abs(place.degrees) * .pi / 180
            let reach = wall.size * (sin(angle) + cos(angle) - 1) / 2
            #expect(place.x - reach >= 0 && place.x + wall.size + reach <= 432)
            #expect(place.y + wall.size + reach <= 684)
        }
        #expect(Set(wall.places.map { "\($0.x)|\($0.y)" }).count == count)
    }

    @Test("Only the spaces in an audio link are encoded, and a missing link is skipped")
    func audioLinks() throws {
        let songs = try RecapFixtures.recap().topSongs
        #expect(songs[0].playbackURL?.absoluteString.hasSuffix("/audio/a-Blue%20Bird%20(evil).mp3") == true)
        #expect(songs[1].playbackURL == nil)
    }

    @Test("Hours move from Eastern time to the listener's time zone")
    func hours() throws {
        let recap = try RecapFixtures.recap()
        let eastern = try RecapStory(recap: recap, timeZone: zone("America/New_York"), now: winter)
        #expect(eastern.hours == recap.hourlyMinutes)
        #expect(eastern.peakHour == 23)
        #expect(eastern.favoriteStart == 22)
        #expect(eastern.favoriteEnd == 1)
        #expect(eastern.listener == .nightOwl)

        let utc = try RecapStory(recap: recap, timeZone: zone("UTC"), now: winter)
        #expect(utc.peakHour == 4)
        #expect(utc.favoriteStart == 3)
        #expect(utc.isFavorite(hour: 5) && !utc.isFavorite(hour: 6))
        #expect(utc.hours.reduce(0, +) == recap.hourlyMinutes.reduce(0, +))
    }

    @Test("A streak counts both of its days, across months")
    func streak() throws {
        let story = try RecapStory(recap: RecapFixtures.recap())
        #expect(story.streakDays == 4)
        #expect(story.isInStreak("2026-09-01") && !story.isInStreak("2026-09-03"))
        #expect(story.dayMarks["2026-08-31"] == .evil)
        #expect(story.dayMarks["2026-09-02"] == .active)
        #expect(RecapDay.dayCount(year: 2028, month: 2) == 29)
    }

    @Test("Neuro stands left and Evil right, whoever wins", arguments: [
        ([("Neuro", 200), ("Evil", 100), ("Someone", 10)], ["Neuro", "", "Evil"], [false, false, true]),
        ([("Evil", 200), ("Neuro", 100), ("Someone", 10)], ["Neuro", "", "Evil"], [true, false, false]),
        ([("Neuro & Evil", 200), ("Neuro", 100)], ["Neuro", "Neuro & Evil"], [false, false]),
        ([("Neuro", 200)], ["Neuro"], [false]),
    ])
    func podiums(artists: [(String, Int)], names: [String], sits: [Bool]) throws {
        let podiums = try RecapStory(recap: RecapFixtures.recap(artists: artists)).podiums
        #expect(podiums.map(\.name) == names)
        #expect(podiums.map(\.sits) == sits)
    }

    @Test("The pair is Team Twins, and guests count for the twin who sings")
    func names() throws {
        #expect(try RecapStory(recap: RecapFixtures.recap(artists: [("Neuro & Evil", 5)])).teamName == "Twins")
        #expect(RecapSinger(name: "Evil & Cerber") == .evil)
        #expect(RecapSinger(name: "Neuro & Vedal") == .neuro)
    }

    @Test("The best Bandle try needs a single winner")
    func bandle() throws {
        #expect(try RecapStory(recap: RecapFixtures.recap()).bestBandleTry == 2)
        let tied = try JSONDecoder().decode(
            KaraokeRecap.self, from: RecapFixtures.json(bandle: #"{"played":4,"winsByTry":[2,2,0,0,0,0],"bestStreak":1}"#)
        )
        #expect(RecapStory(recap: tied).bestBandleTry == nil)
    }

    @Test("Every bundled picture a slide asks for is in the app")
    func assets() async {
        for dancer in RecapDancer.all.values {
            #expect(await RecapArt.frames(of: dancer).count == dancer.frameCount, "\(dancer.name)")
        }
        for name in ["background", "key-art", "logo", "line-purple", "line-blue", "line-pink", "line-blue-2"] {
            #expect(RecapArt.image(name) != nil, "\(name)")
        }
        for artist in ["Neuro & Evil", "Neuro & Vedal", "Evil"] {
            #expect(RecapArt.defaultCover(for: artist) != nil, "\(artist)")
        }
        #expect(Bundle.main.url(forResource: "recap-intro", withExtension: "mp4") != nil)
        #expect(CTFontCopyFamilyName(RecapFont.ctFont(size: 20)) as String == "First Coffee")
    }
}
