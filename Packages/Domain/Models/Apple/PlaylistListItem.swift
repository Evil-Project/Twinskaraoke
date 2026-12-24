nonisolated struct PlaylistListItem: Decodable, Identifiable, Sendable {
    let playlist: Playlist
    var id: String { playlist.id }

    init(from decoder: Decoder) throws {
        let decoded = try Playlist(from: decoder)
        // Public list results never inherit personal status from the payload.
        playlist = Playlist(
            id: decoded.id,
            name: decoded.name,
            songCount: decoded.songCount > 0 ? decoded.songCount : decoded.songListDTOs?.count ?? 0,
            media: decoded.media,
            mosaicMedia: decoded.mosaicMedia,
            songListDTOs: decoded.songListDTOs
        )
    }
}
