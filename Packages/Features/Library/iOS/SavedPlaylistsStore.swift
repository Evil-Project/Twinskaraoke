import Foundation
import SwiftUI
import Observation

@MainActor
@Observable
final class SavedPlaylistsStore {
    static let shared = SavedPlaylistsStore()
    private static let storageKey = "nk.savedPlaylists.v1"
    private(set) var playlists: [Playlist] = []
    // O(1) membership cache for isSaved, which is called per visible
    // playlist count label on every publish.
    private var savedIDs: Set<String> = []
    private let storage: PlaylistMetadataStorage

    init(defaults: UserDefaults = .standard) {
        storage = PlaylistMetadataStorage(defaults: defaults, key: Self.storageKey)
        playlists = storage.load()
        savedIDs = Set(playlists.map(\.id))
    }

    func isSaved(_ playlist: Playlist) -> Bool {
        savedIDs.contains(playlist.id)
    }

    func add(_ playlist: Playlist) {
        guard !playlist.isFavorites else { return }
        if isSaved(playlist) { return }
        playlists.insert(playlist, at: 0)
        savedIDs.insert(playlist.id)
        storage.save(playlists)
    }

    func remove(id: String) {
        playlists.removeAll { $0.id == id }
        savedIDs.remove(id)
        storage.save(playlists)
    }

    func toggle(_ playlist: Playlist) {
        if isSaved(playlist) { remove(id: playlist.id) } else { add(playlist) }
    }
}
