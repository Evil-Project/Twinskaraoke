import Foundation
import Testing
@testable import Twinskaraoke

struct SongSearchPageTests {
    @Test("Search keeps the server total and prefers items over legacy keys")
    func pagedResponse() throws {
        let data = Data(#"{"items":[{"id":"a","title":"A"}],"totalCount":42,"songListDTOs":[]}"#.utf8)
        let page = try KaraokeAPIClient.decodeSongSearchPage(from: data)

        #expect(page.songs.map(\.id) == ["a"])
        #expect(page.totalCount == 42)
    }

    @Test("Fallback responses keep valid songs without inferring the server total", arguments: [
        #"[{"id":"a","title":"A"}]"#,
        #"{"songs":[{"id":"a","title":"A"}]}"#,
        #"{"items":[null,{"id":"a","title":"A"}],"totalCount":42}"#,
    ])
    func fallbackResponse(json: String) throws {
        let page = try KaraokeAPIClient.decodeSongSearchPage(from: Data(json.utf8))

        #expect(page.songs.map(\.id) == ["a"])
        #expect(page.totalCount == nil)
    }

    @Test("A valid empty page and invalid JSON have distinct outcomes")
    func emptyAndInvalidResponses() throws {
        let page = try KaraokeAPIClient.decodeSongSearchPage(from: Data(#"{"items":[],"totalCount":0}"#.utf8))
        #expect(page.songs.isEmpty)
        #expect(page.totalCount == 0)
        #expect(throws: KaraokeAPIClient.APIError.self) {
            try KaraokeAPIClient.decodeSongSearchPage(from: Data("[".utf8))
        }
    }

    @Test("A temporary title can have surrounding text and different capitalization")
    func placeholderTitle() {
        let song = UITestFixtures.song(id: "temp", title: "Track (temporary STREAM audio)", artist: "Artist")
        #expect(song.isStreamPlaceholder)
    }
}
