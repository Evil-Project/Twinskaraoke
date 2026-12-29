import SwiftUI

/// The song rows of `PlaylistDetailView`.
///
/// Its own view with value inputs, compared with `.equatable()`, so the
/// screen's frequent passes (each 2pt of the pull-to-find, the collapsing
/// title) stop here instead of rebuilding every row's identity. Each element
/// yields exactly one view, the row with its separator, so SwiftUI can take
/// the row identities from the ids instead of running every row's body to
/// count what it produces.
struct PlaylistSongList: View, Equatable {
    let playlist: Playlist
    let songs: [Song]
    /// The whole playlist while `songs` holds only the matches of a search.
    var wholePlaylist: [Song]?
    var rowHorizontalPadding: CGFloat = AM.Spacing.screenMargin

    /// What a tapped song plays in. A search narrows what is shown, not what
    /// plays after the song.
    var playbackQueue: [Song] { wholePlaylist ?? songs }

    /// Not the synthesized `==`: `Song` and `Playlist` compare by id only, so
    /// the detail fetch landing with the artists, durations and artwork that
    /// the list DTOs lack would compare equal and leave the rows stale.
    /// Compares every `Song` field instead: a row draws some of them, and its
    /// Play closure hands the captured `Song` (and the queue as context) to
    /// the player, which reads the rest — `audioURL` falls back to `oss`.
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.playlist.id == rhs.playlist.id
            && lhs.rowHorizontalPadding == rhs.rowHorizontalPadding
            && sameContent(lhs.songs, rhs.songs)
            && sameContent(lhs.wholePlaylist ?? [], rhs.wholePlaylist ?? [])
    }

    /// Two copies of one array can't differ, so they are not read. This runs
    /// for every row that scrolls in, not only on a pass of the screen: the
    /// rows' Play closures capture the list, and SwiftUI compares a new closure
    /// with the one it replaces. Going through a long playlist each time cost
    /// a good part of a frame.
    static func sameContent(
        _ lhs: [Song],
        _ rhs: [Song],
        isSame: (Song, Song) -> Bool = { RowContent($0) == RowContent($1) }
    ) -> Bool {
        guard lhs.count == rhs.count else { return false }
        let isOneArray = lhs.withUnsafeBufferPointer { lhs in
            rhs.withUnsafeBufferPointer { lhs.baseAddress == $0.baseAddress }
        }
        return isOneArray || zip(lhs, rhs).allSatisfy(isSame)
    }

    private struct RowContent: Equatable {
        let id: String
        let title: String
        let metadata: Song.RowMetadata
        let absolutePath: String?
        let cloudflareID: String?
        let coverPath: String?
        let coverCloudflareID: String?
        let userUploaded: Bool?
        let oss: String?
        let order: Int?

        init(_ song: Song) {
            id = song.id
            title = song.title
            metadata = song.rowMetadata
            absolutePath = song.absolutePath
            cloudflareID = song.cloudflareID
            coverPath = song.coverArt?.absolutePath
            coverCloudflareID = song.coverArt?.cloudflareId
            userUploaded = song.userUploaded
            oss = song.oss
            order = song.order
        }
    }

    var body: some View {
        LazyVStack(spacing: 0) {
            ForEach(songs.enumerated().map { PositionedPlaylistSong(offset: $0.offset, song: $0.element) }) { item in
                VStack(spacing: 0) {
                    Button {
                        play(item.song)
                    } label: {
                        PlaylistRow(song: item.song, showsArtwork: true, horizontalPadding: rowHorizontalPadding)
                            .contentShape(Rectangle())
                            .songRowAccessibility(song: item.song) {
                                play(item.song)
                            }
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.985, dim: 0.78, haptic: .selection))
                    .accessibilityHint("Starts playback.")
                    .accessibilityIdentifier("PlaylistDetail.song.\(item.offset).\(item.song.id)")
                    if item.offset < songs.count - 1 {
                        Divider().padding(.leading, rowHorizontalPadding + 60)
                    }
                }
            }
        }
    }

    private func play(_ song: Song) {
        AppHaptic.selection.play()
        PlaylistPlayback.play(song, from: playlist, context: playbackQueue)
    }
}
