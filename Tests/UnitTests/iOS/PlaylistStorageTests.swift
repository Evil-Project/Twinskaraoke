import Foundation
import Testing
@testable import Twinskaraoke

@MainActor
struct PlaylistStorageTests {
    @Test func historyResetDoesNotRemoveSavedPlaylists() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let saved = SavedPlaylistsStore(defaults: defaults)
        let history = RecentlyPlayedStore(defaults: defaults)
        let playlist = Playlist(id: "one", name: "One", songCount: 2, mosaicMedia: nil, songListDTOs: nil)
        saved.add(playlist)
        history.record(playlist)
        history.record(playlist)
        #expect(RecentlyPlayedStore(defaults: defaults).playlists.map(\.id) == [playlist.id])
        history.reset()
        #expect(RecentlyPlayedStore(defaults: defaults).playlists.isEmpty)
        let restored = SavedPlaylistsStore(defaults: defaults)
        #expect(restored.isSaved(playlist))
        restored.remove(id: playlist.id)
        #expect(SavedPlaylistsStore(defaults: defaults).playlists.isEmpty)
    }
}
