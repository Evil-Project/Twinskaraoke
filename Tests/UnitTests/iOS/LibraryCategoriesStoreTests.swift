import Foundation
import Testing
@testable import Twinskaraoke

@MainActor
@Suite("Library categories")
struct LibraryCategoriesStoreTests {
    private func makeDefaults() -> UserDefaults {
        let name = "LibraryCategoriesStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test("A fresh store shows every category in the default order")
    func defaults() {
        let store = LibraryCategoriesStore(defaults: makeDefaults())
        #expect(store.order == LibraryCategory.allCases)
        #expect(store.hidden.isEmpty)
        #expect(store.visibleCategories == LibraryCategory.allCases)
    }

    @Test("Hidden categories keep their place but leave the visible list")
    func hiding() {
        let store = LibraryCategoriesStore(defaults: makeDefaults())
        store.update(order: LibraryCategory.allCases, hidden: [.artists, .randomSongs])
        #expect(store.order == LibraryCategory.allCases)
        #expect(!store.visibleCategories.contains(.artists))
        #expect(!store.visibleCategories.contains(.randomSongs))
        #expect(store.visibleCategories.count == LibraryCategory.allCases.count - 2)
    }

    @Test("A reordered, partly hidden list survives a relaunch")
    func persistence() {
        let defaults = makeDefaults()
        let reordered: [LibraryCategory] = [.songs, .playlists] + LibraryCategory.allCases.filter { $0 != .songs && $0 != .playlists }
        LibraryCategoriesStore(defaults: defaults).update(order: reordered, hidden: [.uploaded])

        let relaunched = LibraryCategoriesStore(defaults: defaults)
        #expect(relaunched.order == reordered)
        #expect(relaunched.hidden == [.uploaded])
        #expect(relaunched.visibleCategories.first == .songs)
    }

    @Test("Going back to the default list clears what was saved")
    func defaultListIsNotStored() {
        let defaults = makeDefaults()
        let store = LibraryCategoriesStore(defaults: defaults)
        store.update(order: LibraryCategory.allCases.reversed(), hidden: [.songs])
        #expect(defaults.data(forKey: LibraryCategoriesStore.storageKey) != nil)

        store.update(order: LibraryCategory.allCases, hidden: [])
        #expect(defaults.object(forKey: LibraryCategoriesStore.storageKey) == nil)
    }

    @Test("Unknown and repeated stored names are dropped; missing categories come last, shown")
    func normalization() {
        let normalized = LibraryCategoriesStore.normalized(
            order: ["songs", "retired", "songs", "artists"],
            hidden: ["artists", "retired"]
        )
        let rest = LibraryCategory.allCases.filter { $0 != .songs && $0 != .artists }
        #expect(normalized.order == [.songs, .artists] + rest)
        #expect(normalized.hidden == [.artists])
    }

    @Test("Saving a partial order keeps every category reachable")
    func partialOrder() {
        let store = LibraryCategoriesStore(defaults: makeDefaults())
        store.update(order: [.randomSongs], hidden: [])
        #expect(store.order.first == .randomSongs)
        #expect(Set(store.order) == Set(LibraryCategory.allCases))
        #expect(store.order.count == LibraryCategory.allCases.count)
    }

    @Test("A category hidden but missing from the stored order comes back shown")
    func hiddenButUnlistedIsShown() {
        let normalized = LibraryCategoriesStore.normalized(order: ["songs"], hidden: ["songs", "artists"])
        #expect(normalized.hidden == [.songs])

        let store = LibraryCategoriesStore(defaults: makeDefaults())
        store.update(order: [.songs], hidden: [.songs, .artists])
        #expect(store.visibleCategories.contains(.artists))
    }

    @Test("A stored value that can't be read is cleared, and the default list is used")
    func unreadableStoredValueIsCleared() {
        let defaults = makeDefaults()
        defaults.set(Data("not json".utf8), forKey: LibraryCategoriesStore.storageKey)
        let store = LibraryCategoriesStore(defaults: defaults)
        #expect(store.order == LibraryCategory.allCases)
        #expect(store.hidden.isEmpty)
        #expect(defaults.object(forKey: LibraryCategoriesStore.storageKey) == nil)
    }

    @Test("An editor's Done keeps changes saved elsewhere since it opened")
    func staleEditorKeepsOtherSaves() {
        let store = LibraryCategoriesStore(defaults: makeDefaults())
        let baseOrder = store.order
        let baseHidden = store.hidden

        // Another window hides Songs and moves Random Songs first.
        let moved = [LibraryCategory.randomSongs] + LibraryCategory.allCases.dropLast()
        store.update(order: moved, hidden: [.songs])

        // This editor, opened before that, only hid Artists.
        store.update(order: baseOrder, hidden: [.artists], editedFrom: baseOrder, hidden: baseHidden)
        #expect(store.hidden == [.songs, .artists])
        #expect(store.order == moved)
    }

    @Test("An editor that reordered or showed categories wins for those")
    func editorChangesApply() {
        let store = LibraryCategoriesStore(defaults: makeDefaults())
        store.update(order: LibraryCategory.allCases, hidden: [.uploaded])
        let baseOrder = store.order
        let baseHidden = store.hidden
        store.update(order: LibraryCategory.allCases, hidden: [.uploaded, .songs])

        let reordered = Array(LibraryCategory.allCases.reversed())
        store.update(order: reordered, hidden: [], editedFrom: baseOrder, hidden: baseHidden)
        #expect(store.order == reordered)
        #expect(store.hidden == [.songs])
    }

    @Test("Without defaults (UI test mode) edits apply but aren't kept")
    func noDefaults() {
        let store = LibraryCategoriesStore(defaults: nil)
        store.update(order: LibraryCategory.allCases, hidden: [.downloaded])
        #expect(store.hidden == [.downloaded])
        #expect(LibraryCategoriesStore(defaults: nil).hidden.isEmpty)
    }
}
