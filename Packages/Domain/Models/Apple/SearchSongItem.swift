import Foundation

nonisolated struct SearchSongItem: Codable, Identifiable, Sendable {
    let id: String
    let title: String
    let duration: Int
    let absolutePath: String?
    let originalArtists: [String]?
    let coverArtists: [String]?
    let coverArt: SearchMedia?
    let cloudflareId: String?
    let oss: String?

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
        ArtworkURLBuilder.imageURL(
            cloudflareID: cloudflareId,
            path: coverArt?.absolutePath,
            variant: variant
        )
    }

    var originalArtistDisplay: String {
        originalArtists?.joined(separator: ", ") ?? ""
    }

    func toSong() -> Song? {
        // Oss-only uploads have no absolutePath; mirror Song.audioURL's fallback
        // chain and accept the item when either source yields a playable URL.
        let song = Song(
            id: id,
            title: title,
            duration: duration,
            absolutePath: absolutePath,
            cloudflareID: cloudflareId,
            coverArt: coverArt.map { SongMedia(absolutePath: $0.absolutePath) },
            originalArtists: originalArtists,
            coverArtists: coverArtists,
            userUploaded: nil,
            oss: oss
        )
        return song.audioURL != nil ? song : nil
    }
}
