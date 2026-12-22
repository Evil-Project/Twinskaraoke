import Foundation
import SwiftUI
import Observation

@MainActor
@Observable
final class RecentlyPlayedStore {
    static let shared = RecentlyPlayedStore()
    private static let storageKey = "nk.recentlyPlayed.playlists.v1"
    private static let limit = 20
    private(set) var playlists: [Playlist] = []

    private let storage: PlaylistMetadataStorage

    init(defaults: UserDefaults = .standard) {
        storage = PlaylistMetadataStorage(defaults: defaults, key: Self.storageKey)
        playlists = storage.load()
    }

    static func resetPersistedHistoryForUITesting() {
        UserDefaults.standard.removeObject(forKey: Self.storageKey)
    }

    func record(_ playlist: Playlist) {
        var next = playlists.filter { $0.id != playlist.id }
        next.insert(playlist, at: 0)
        if next.count > Self.limit { next = Array(next.prefix(Self.limit)) }
        playlists = next
        storage.save(playlists)
    }

    func reset() {
        playlists = []
        storage.reset()
    }
}
