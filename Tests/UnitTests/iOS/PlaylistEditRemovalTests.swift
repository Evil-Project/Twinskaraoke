import Foundation
import Testing
@testable import Twinskaraoke

/// The playlist editor's trash button asks first, as the other two ways to
/// remove a song from a playlist do. It used to remove the selection at once.
struct PlaylistEditRemovalTests {
    private typealias Row = PendingPlaylistEditRemoval.Row

    private let hero = Row(id: UUID(), title: "Hero")
    private let cure = Row(id: UUID(), title: "Cure For Me")

    @Test func askingToRemoveRowsPresentsTheConfirmation() {
        var pending = PendingPlaylistEditRemoval()
        #expect(!pending.isPresented)

        pending.request([hero, cure])

        #expect(pending.isPresented)
        #expect(pending.rows == [hero, cure])
    }

    @Test func anEmptySelectionAsksNothing() {
        var pending = PendingPlaylistEditRemoval()
        pending.request([])
        #expect(!pending.isPresented)
    }

    @Test func oneSongIsNamedAndSeveralAreCounted() {
        var pending = PendingPlaylistEditRemoval()

        pending.request([hero])
        let single = pending.message(playlistName: "Favorites")
        #expect(single.contains("Hero"))
        #expect(single.contains("Favorites"))

        pending.request([hero, cure])
        let several = pending.message(playlistName: "Favorites")
        #expect(several.contains("2"))
        #expect(!several.contains("Hero"))
        #expect(several.contains("Favorites"))
    }

    @Test func closingTheConfirmationKeepsItsTextWhileItFades() {
        var pending = PendingPlaylistEditRemoval()
        pending.request([hero])
        let message = pending.message(playlistName: "Favorites")

        pending.isPresented = false

        #expect(pending.message(playlistName: "Favorites") == message)
    }
}
