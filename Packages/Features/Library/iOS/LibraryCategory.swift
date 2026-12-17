import Foundation

/// A row of Library's category list, in its default order.
///
/// The raw values are what `LibraryCategoriesStore` saves, so never rename
/// one. A new case can go anywhere: people who already edited the list get it
/// at the end, shown.
nonisolated enum LibraryCategory: String, CaseIterable, Identifiable, Sendable {
    case playlists
    case setlists
    case artists
    case songs
    case downloaded
    case uploaded
    case artGallery
    case videoGallery
    case randomSongs

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .playlists: String(localized: "Playlists")
        case .setlists: String(localized: "Karaoke Setlists")
        case .artists: String(localized: "Artists")
        case .songs: String(localized: "Songs")
        case .downloaded: String(localized: "Downloaded")
        case .uploaded: String(localized: "Uploaded")
        case .artGallery: String(localized: "Art Gallery")
        case .videoGallery: String(localized: "Video Gallery")
        case .randomSongs: String(localized: "Random Songs")
        }
    }

    var systemImage: String {
        switch self {
        case .playlists: "music.note.list"
        case .setlists: "list.bullet.rectangle"
        case .artists: "music.mic"
        case .songs: "music.note"
        case .downloaded: "arrow.down.circle"
        case .uploaded: "arrow.up.circle"
        case .artGallery: "paintpalette"
        case .videoGallery: "play.rectangle"
        case .randomSongs: "shuffle"
        }
    }
}
