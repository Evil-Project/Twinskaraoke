import Foundation

nonisolated enum SongPayloadDecoder {
    static func decodeSongs(from data: Data?) -> [Song]? {
        guard let data else { return nil }
        let decoder = JSONDecoder()

        // A payload matching a known shape but containing no songs is a valid
        // empty list (e.g. an empty uploads library), not a decode failure;
        // nil is reserved for payloads where no shape matched at all.
        if let wrapped = try? decoder.decode(WrappedSongs.self, from: data) {
            return wrapped.songs ?? []
        }
        if let list = try? decoder.decode(SongCollection.self, from: data) {
            return list.songs
        }
        return nil
    }

    static func decodePlaylistSongs(from decoder: Decoder) throws -> [Song]? {
        try WrappedSongs(from: decoder).songs?.inPlaylistOrder()
    }

    private struct WrappedSongs: Decodable {
        let songs: [Song]?

        private enum CodingKeys: String, CodingKey {
            case songListDTOs, items, songs, favorites
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            // The first valid array wins, even when empty. A missing list stays nil on a playlist.
            for key in [CodingKeys.songListDTOs, .items, .songs, .favorites] {
                if let list = try? container.decode(SongCollection.self, forKey: key) {
                    songs = list.songs
                    return
                }
            }
            songs = nil
        }
    }

    private struct SongCollection: Decodable, Sendable {
        let songs: [Song]

        init(from decoder: Decoder) throws {
            var container = try decoder.unkeyedContainer()
            var decoded: [Song] = []
            while !container.isAtEnd {
                let elementDecoder = try container.superDecoder()
                if let song = try? Song(from: elementDecoder) {
                    decoded.append(song)
                } else if let envelope = try? FavoriteSongEnvelope(from: elementDecoder),
                          let song = envelope.song
                {
                    decoded.append(song)
                }
            }
            songs = decoded
        }
    }
}
