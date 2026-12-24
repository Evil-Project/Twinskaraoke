import Foundation
import Testing
@testable import Twinskaraoke

struct PlaylistPayloadTests {
    @Test("Playlist decoders sort all supported song lists while generic decoding preserves wire order",
          arguments: ["songListDTOs", "items", "songs", "favorites"])
    func songListKeys(key: String) throws {
        let data = Data("""
            {"id":"p","name":"List","\(key)":[
                {"id":"b","title":"B","order":2},
                null,
                {"songDTO":{"id":"a","title":"A","order":5},"order":1}
            ]}
            """.utf8)
        let decoder = JSONDecoder()
        let playlist = try decoder.decode(Playlist.self, from: data)
        let detail = try decoder.decode(PlaylistDetail.self, from: data)
        let item = try decoder.decode(PlaylistListItem.self, from: data)

        #expect(playlist.songListDTOs?.map(\.id) == ["a", "b"])
        #expect(detail.songListDTOs.map(\.id) == ["a", "b"])
        #expect(item.playlist.songListDTOs?.map(\.id) == ["a", "b"])
        #expect(SongPayloadDecoder.decodeSongs(from: data)?.map(\.id) == ["b", "a"])
    }

    @Test("An empty array wins over lower-priority keys, but an invalid array does not")
    func firstDecodableArray() throws {
        let data = Data(#"{"id":"p","name":"List","songListDTOs":false,"items":[],"songs":[{"id":"a","title":"A"}]}"#.utf8)
        let playlist = try JSONDecoder().decode(Playlist.self, from: data)
        #expect(playlist.songListDTOs?.isEmpty == true)
        #expect(SongPayloadDecoder.decodeSongs(from: data)?.isEmpty == true)
    }

    @Test("Only playlist summaries distinguish missing songs from an empty list")
    func missingSongs() throws {
        let data = Data(#"{"id":"p","name":"List"}"#.utf8)
        let decoder = JSONDecoder()
        let playlist = try decoder.decode(Playlist.self, from: data)
        let detail = try decoder.decode(PlaylistDetail.self, from: data)

        #expect(playlist.songListDTOs == nil)
        #expect(detail.songListDTOs.isEmpty)
        #expect(SongPayloadDecoder.decodeSongs(from: data)?.isEmpty == true)
    }

    @Test("A public list item ignores personal status and keeps its declared count and artwork")
    func publicListItem() throws {
        let data = Data(#"{"id":"p","name":"List","count":7,"isPersonal":true,"media":{"absolutePath":"cover.jpg"}}"#.utf8)
        let decoder = JSONDecoder()
        let playlist = try decoder.decode(Playlist.self, from: data)
        let item = try decoder.decode(PlaylistListItem.self, from: data)

        #expect(playlist.isPersonal)
        #expect(!item.playlist.isPersonal)
        #expect(item.playlist.songCount == 7)
        #expect(item.playlist.media?.absolutePath == "cover.jpg")
    }
}
