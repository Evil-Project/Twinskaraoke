import Foundation
import Testing
@testable import Twinskaraoke

@MainActor
@Suite("Library catalog search")
struct LibraryCatalogSearchTests {
    private func artist(_ id: String, _ name: String, summary: String? = nil) -> Artist {
        Artist(id: id, name: name, summary: summary, imagePath: nil, songCount: 1, songListDTOs: nil)
    }

    private func song(_ id: String, _ title: String, artist: String = "Artist") -> Song {
        UITestFixtures.song(id: id, title: title, artist: artist)
    }

    private func waitUntil(_ condition: () -> Bool) async throws {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(5))
        while !condition(), clock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        try #require(condition(), "Condition not met within five seconds")
    }

    @Test("Artists past the loaded pages are found through the server")
    func artistsSearchServer() async {
        var queries: [String] = []
        let model = ArtistsViewModel(searchArtists: { query in
            queries.append(query)
            // Loose server matching, as the real endpoint does.
            return [self.artist("joji", "Joji"), self.artist("tdg", "Three Days Grace")]
        })
        model.artists = [artist("abba", "ABBA"), artist("a-joji-fan", "A Joji Fan")]

        // Loaded matches show immediately, before the server answers.
        #expect(model.matches(for: "joji").map(\.id) == ["a-joji-fan"])

        await model.search("joji")
        #expect(queries == ["joji"])
        #expect(!model.isSearching)
        // The server's loose match is dropped; results are merged in name order.
        #expect(model.matches(for: "joji").map(\.id) == ["a-joji-fan", "joji"])
        // A different query does not reuse these results.
        #expect(model.matches(for: "abba").map(\.id) == ["abba"])
    }

    @Test("A superseded artist search does not commit")
    func artistsSearchCancellation() async throws {
        var reply: CheckedContinuation<[Artist], Never>?
        let model = ArtistsViewModel(searchArtists: { _ in
            await withCheckedContinuation { reply = $0 }
        })
        let task = Task { await model.search("joji") }
        // Cancel only once the request is actually in flight.
        try await waitUntil { reply != nil }
        task.cancel()
        reply?.resume(returning: [artist("joji", "Joji")])
        await task.value
        #expect(model.searchResults.isEmpty)
        #expect(model.matches(for: "joji").isEmpty)

        await model.search("")
        #expect(!model.isSearching)
        #expect(model.searchedQuery.isEmpty)
    }

    @Test("A failed artist search is told apart from one without matches")
    func artistsSearchFailure() async {
        var isOffline = true
        let model = ArtistsViewModel(searchArtists: { _ in
            if isOffline { throw URLError(.notConnectedToInternet) }
            return [self.artist("joji", "Joji")]
        })

        await model.search("joji")
        #expect(model.searchFailed)
        #expect(!model.isSearching)
        #expect(model.matches(for: "joji").isEmpty)

        // Trying the same query again clears the failure.
        isOffline = false
        await model.search("joji")
        #expect(!model.searchFailed)
        #expect(model.matches(for: "joji").map(\.id) == ["joji"])
    }

    @Test("Clearing the query forgets a failed artist search")
    func artistsSearchFailureClears() async {
        let model = ArtistsViewModel(searchArtists: { _ in throw URLError(.timedOut) })
        await model.search("joji")
        #expect(model.searchFailed)

        await model.search("")
        #expect(!model.searchFailed)
    }

    @Test("A cancelled artist request does not end the search that replaced it")
    func artistsSearchCancelledRequest() async throws {
        var replies: [String: CheckedContinuation<[Artist], any Error>] = [:]
        let model = ArtistsViewModel(searchArtists: { query in
            try await withCheckedThrowingContinuation { replies[query] = $0 }
        })
        let first = Task { await model.search("jo") }
        try await waitUntil { replies["jo"] != nil }
        first.cancel()
        let second = Task { await model.search("joji") }
        try await waitUntil { replies["joji"] != nil }

        // URLSession reports its own error for a cancelled request, not
        // `CancellationError`.
        replies["jo"]?.resume(throwing: URLError(.cancelled))
        await first.value
        #expect(model.isSearching)
        #expect(model.searchedQuery.isEmpty)

        replies["joji"]?.resume(returning: [artist("joji", "Joji")])
        await second.value
        #expect(!model.isSearching)
        #expect(model.matches(for: "joji").map(\.id) == ["joji"])
    }

    @Test("Library songs search reaches songs that are not loaded yet")
    func songsSearchServer() async throws {
        // Fixture artists read "… · Cover by Neuro", so the query avoids that.
        let model = LibrarySongsViewModel(searchSongs: { _ in
            [self.song("remote", "Send Me an Angel"), self.song("local", "Angel Song")]
        })
        model.songs = [song("local", "Angel Song"), song("other", "Other")]
        model.searchText = "angel"
        try await waitUntil { model.displayedSongs.count == 2 && !model.isSearchingRemotely }
        // Local matches first, the server's extras after, no duplicates.
        #expect(model.displayedSongs.map(\.id) == ["local", "remote"])

        model.sort = .title
        #expect(model.displayedSongs.map(\.id) == ["local", "remote"])

        model.searchText = ""
        try await waitUntil { model.displayedSongs.contains { $0.id == "other" } }
        #expect(Set(model.displayedSongs.map(\.id)) == ["local", "other"])
    }

    @Test("A found library song plays in all loaded songs, not only the matches")
    func foundSongQueuesLoadedSongs() async throws {
        let model = LibrarySongsViewModel(searchSongs: { _ in [self.song("remote", "Send Me an Angel")] })
        model.songs = [song("zebra", "Zebra"), song("local", "Angel Song"), song("other", "Other")]
        model.searchText = "angel"
        try await waitUntil { model.displayedSongs.count == 2 && !model.isSearchingRemotely }

        #expect(model.playbackQueue.map(\.id) == ["zebra", "local", "other"])
        #expect(model.playbackQueue(for: model.songs[1]).map(\.id) == ["zebra", "local", "other"])
        // Only the server knows this one; it plays with the loaded songs too.
        let remote = try #require(model.displayedSongs.last)
        #expect(model.playbackQueue(for: remote).map(\.id) == ["remote", "zebra", "local", "other"])

        model.sort = .title
        #expect(model.playbackQueue.map(\.id) == ["local", "other", "zebra"])
        #expect(model.playbackQueue(for: remote).map(\.id) == ["local", "other", "remote", "zebra"])
    }

    @Test("Songs found before any page has loaded can still be played")
    func foundSongsWithoutLoadedPages() async throws {
        let model = LibrarySongsViewModel(searchSongs: { _ in
            [self.song("one", "Angel One"), self.song("two", "Angel Two")]
        })
        model.searchText = "angel"
        try await waitUntil { model.displayedSongs.count == 2 }

        #expect(model.playbackQueue.map(\.id) == ["one", "two"])
        #expect(model.playbackQueue(for: model.displayedSongs[1]).map(\.id) == ["one", "two"])
    }

    @Test("A found upload plays in all uploads, in the chosen order")
    func foundUploadQueuesAllUploads() async throws {
        let model = UploadedSongsViewModel()
        model.songs = [song("zebra", "Zebra"), song("angel", "Angel Song"), song("other", "Other")]
        model.searchText = "angel"
        try await waitUntil { model.displayedSongs.map(\.id) == ["angel"] }

        #expect(model.playbackQueue.map(\.id) == ["zebra", "angel", "other"])
        model.sort = .title
        #expect(model.playbackQueue.map(\.id) == ["angel", "other", "zebra"])
    }

    @Test("A hanging song search does not keep the view model alive")
    func songsSearchDoesNotRetainModel() async throws {
        var started = false
        weak var released: LibrarySongsViewModel?
        do {
            let model = LibrarySongsViewModel(searchSongs: { _ in
                started = true
                try await Task.sleep(for: .seconds(60))
                return []
            })
            released = model
            model.searchText = "angel"
            try await waitUntil { started }
        }
        try await waitUntil { released == nil }
    }

    @Test("A failed server search still shows the loaded matches")
    func songsSearchFailure() async throws {
        let model = LibrarySongsViewModel(searchSongs: { _ in throw URLError(.notConnectedToInternet) })
        model.songs = [song("local", "Angel Song"), song("other", "Other")]
        model.searchText = "angel"
        try await waitUntil { !model.isSearchingRemotely && model.displayedSongs.count == 1 }
        #expect(model.displayedSongs.map(\.id) == ["local"])
    }
}
