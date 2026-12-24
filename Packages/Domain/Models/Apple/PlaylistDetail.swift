nonisolated struct PlaylistDetail: Codable, Sendable {
    let id: String
    let name: String
    let songListDTOs: [Song]

    private enum CodingKeys: String, CodingKey {
        case id, name, songListDTOs
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        songListDTOs = try SongPayloadDecoder.decodePlaylistSongs(from: decoder) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(songListDTOs, forKey: .songListDTOs)
    }
}
