import Foundation

nonisolated struct Playlist: Codable, Identifiable, Hashable, Sendable {
    static let favoritesID = "__favorites__"
    let id: String
    let name: String
    let songCount: Int
    let media: PlaylistMedia?
    let mosaicMedia: [Media]?
    let songListDTOs: [Song]?
    var isPersonal: Bool = false

    private enum CodingKeys: String, CodingKey {
        case id, name, songCount, count, media, mosaicMedia, songListDTOs
        case isPersonal
    }

    init(
        id: String,
        name: String,
        songCount: Int,
        media: PlaylistMedia? = nil,
        mosaicMedia: [Media]?,
        songListDTOs: [Song]?,
        isPersonal: Bool = false
    ) {
        self.id = id
        self.name = name
        self.songCount = songCount
        self.media = media
        self.mosaicMedia = mosaicMedia
        self.songListDTOs = songListDTOs
        self.isPersonal = isPersonal
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        if let value = try? container.decode(Int.self, forKey: .songCount) {
            songCount = value
        } else {
            songCount = (try? container.decode(Int.self, forKey: .count)) ?? 0
        }
        media = try? container.decodeIfPresent(PlaylistMedia.self, forKey: .media)
        mosaicMedia =
            (try? container.decodeIfPresent(LossyArray<Media>.self, forKey: .mosaicMedia)?.elements)
                ?? (try? container.decodeIfPresent([Media].self, forKey: .mosaicMedia))
        songListDTOs = try SongPayloadDecoder.decodePlaylistSongs(from: decoder)
        isPersonal = (try? container.decodeIfPresent(Bool.self, forKey: .isPersonal)) ?? false
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(songCount, forKey: .songCount)
        try container.encodeIfPresent(media, forKey: .media)
        try container.encodeIfPresent(mosaicMedia, forKey: .mosaicMedia)
        try container.encodeIfPresent(songListDTOs, forKey: .songListDTOs)
        try container.encode(isPersonal, forKey: .isPersonal)
    }

    var imageURL: URL? {
        imageURL(variant: .card)
    }

    var thumbnailURL: URL? {
        imageURL(variant: .thumbnail)
    }

    var rowImageURL: URL? {
        imageURL(variant: .row)
    }

    func imageURL(variant: ArtworkImageVariant) -> URL? {
        if let url = ArtworkURLBuilder.imageURL(
            cloudflareID: media?.cloudflareId,
            path: media?.absolutePath,
            variant: variant
        ) {
            return url
        }
        if let media = mosaicMedia?.first,
           let url = ArtworkURLBuilder.imageURL(
               cloudflareID: media.cloudflareId,
               path: media.absolutePath,
               variant: variant
           )
        {
            return url
        }
        guard let song = songListDTOs?.first else { return nil }
        switch variant {
        case .row:
            return song.rowImageURL
        case .thumbnail:
            return song.thumbnailURL
        case .hero:
            return song.heroImageURL
        case .fullHD:
            return song.fullHDImageURL
        default:
            return song.imageURL
        }
    }

    var isFavorites: Bool { id == Self.favoritesID }

    var songCountText: String {
        SongCountText.songs(songCount)
    }

    /// Identity-based equality and hashing: two `Playlist` values are equal (and
    /// hash the same) when they share an `id`, even if their metadata differs.
    /// Do not use `==` to detect metadata changes between two instances.
    static func == (lhs: Playlist, rhs: Playlist) -> Bool { lhs.id == rhs.id }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
