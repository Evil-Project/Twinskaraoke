import Foundation
@testable import Twinskaraoke

/// Made-up numbers in the shape of the website's file.
enum RecapSiteFixtures {
    /// `lists` replaces the artworks, soundbites and quotes.
    static func recap(year: Int = 2026, radio: String? = nil, topPlaylist: String? = nil, lists: String? = nil) throws -> KaraokeSiteRecap {
        let hours = Array(repeating: "12.5", count: 24).joined(separator: ",")
        let onAir = """
            {"onAirSince":"2026-02-06","hours":264000,"averageListeners":33,"mostListeners":96,"mostListenersOn":"2026-12-17",
             "songsPlayed":125000,"songsRequested":6200,"mostRequested":"One","listenersByHour":[\(hours)]}
            """
        let playlist = #"{"name":"Mix","createdBy":"someone","plays":9,"imageUrl":"https://example.org/p"}"#
        let json = """
            {"year":\(year),"createdAtUtc":"2027-01-01T20:14:20Z","hours":513596.4,"plays":1000,"listeners":40,
             "genres":[{"name":"Pop","count":5}],
             "singers":[{"name":"Evil","count":400},{"name":"Neuro","count":300},{"name":"Neuro & Evil","count":200},{"name":"Evil & Vedal","count":100}],
             "topSongs":[{"title":"One","artist":null,"coverArtist":"Evil","imageUrl":null,"plays":5}],
             "traffic":{"requests":338341328,"bytes":125784895566570,"threats":294468,"countries":198,"topCountries":[{"name":"Poland","requests":3}]},
             "covers":[{"name":"Neuro","count":6},{"name":"Evil","count":5}],
             "artworkCount":8,"artistCount":2,"artworks":\(lists ?? #"[{"artist":"A","imageUrl":"https://example.org/a"}]"#),
             "soundbiteCount":9,"soundbitePlays":8,"soundbitesByRachinova":7,
             "soundbites":\(lists ?? #"[{"who":"evil","text":"REAL VOICE","seconds":6.5,"audioUrl":"https://storage.neurokaraoke.com/soundbites/Evil/Real Voice.mp3"},{"who":"someone","text":"Hi","seconds":1,"audioUrl":"https://storage.neurokaraoke.com/soundbites/a%20b.mp3"}]"#),
             "karaokeVideoCount":3,"videoThumbnails":[],"radio":\(radio ?? onAir),
             "quotes":\(lists ?? #"[{"evil":true,"text":"Hello","date":"2026-01-04","upvotes":3,"seconds":12.4,"videoUrl":"https://example.org/v.m3u8","submitter":null}]"#),
             "playlistCount":4,"privatePlaylistCount":3,"playlistSongCount":12,"topPlaylist":\(topPlaylist ?? playlist),
             "playlistCovers":[],"playlistFavorite":null,"avatars":{},"somethingNew":{}}
            """
        return try JSONDecoder().decode(KaraokeSiteRecap.self, from: Data(json.utf8))
    }
}
