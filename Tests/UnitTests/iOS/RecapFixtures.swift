import Foundation
@testable import Twinskaraoke

/// Made-up numbers in the shape the server sends.
enum RecapFixtures {
    static func json(
        year: Int = 2026,
        artists: String = #"[{"name":"Neuro","minutes":2310},{"name":"Evil","minutes":1828},{"name":"Neuro & Evil","minutes":420}]"#,
        bandle: String = #"{"played":10,"winsByTry":[1,4,2,1,0,0],"bestStreak":5,"future":true}"#,
        avatar: String = "null",
        badges: String? = nil
    ) -> Data {
        Data("""
            {"username":"listener","avatarUrl":\(avatar),"year":\(year),"minutesListened":4812,"plays":1386,
             "coverArtists":\(artists),
             "topSongs":[
               {"songId":"a","title":"One","artist":"","coverArtist":"Neuro","imageUrl":null,
                "audioUrl":"https://storage.neurokaraoke.com/audio/a-Blue Bird%20(evil).mp3","plays":64,"minutes":340},
               {"songId":"b","title":"Two","artist":"Someone","coverArtist":"Evil","imageUrl":null,"audioUrl":null,"plays":3,"minutes":9}],
             "hourlyMinutes":[433,289,192,96,48,29,29,48,72,96,96,120,144,144,154,173,192,241,269,308,337,337,457,505],
             "streakStart":"2026-08-30","streakEnd":"2026-09-02",
             "activeDays":["2026-08-30","2026-08-31","2026-09-01","2026-09-02"],"daySingers":"NEBO","lastDay":"2026-12-30",
             "bandle":\(bandle),\(badges.map { "\"badges\":\($0)," } ?? "")"shareCode":"abc123","videoPath":null,"somethingNew":[1,2]}
            """.utf8)
    }

    static func recap(year: Int = 2026) throws -> KaraokeRecap {
        try JSONDecoder().decode(KaraokeRecap.self, from: json(year: year))
    }

    static func recap(artists: [(String, Int)]) throws -> KaraokeRecap {
        let list = artists.map { #"{"name":"\#($0.0)","minutes":\#($0.1)}"# }.joined(separator: ",")
        return try JSONDecoder().decode(KaraokeRecap.self, from: json(artists: "[\(list)]"))
    }
}
