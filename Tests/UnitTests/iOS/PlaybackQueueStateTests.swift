import Foundation
import Testing
@testable import Twinskaraoke

@Suite("Playback queue state")
struct PlaybackQueueStateTests {
    @Test("Crossfade follows Repeat All through a collection and skips same-song replays")
    func crossfadeTargetFollowsQueue() {
        let songs = fixtures(2)
        var queue = PlaybackQueueState()
        queue.beginInOrder(context: songs)

        #expect(queue.crossfadeTarget(after: songs[0], repeatMode: .all) == songs[1])
        #expect(queue.crossfadeTarget(after: songs[1], repeatMode: .all) == songs[0])
        #expect(queue.crossfadeTarget(after: songs[1], repeatMode: .off) == nil)
        #expect(queue.crossfadeTarget(after: songs[0], repeatMode: .one) == nil)

        queue.selectSingleSong()
        #expect(queue.crossfadeTarget(after: songs[0], repeatMode: .all) == nil)
        queue.beginInOrder(context: [songs[0]])
        #expect(queue.crossfadeTarget(after: songs[0], repeatMode: .all) == nil)
    }

    @Test("Playback session preserves position, shuffle order and unshuffle context")
    func sessionRoundTrip() throws {
        let songs = fixtures(4)
        var queue = PlaybackQueueState()
        queue.beginInOrder(context: songs)
        queue.toggleShuffle(current: songs[1], shuffling: { Array($0.reversed()) })
        let snapshot = PlaybackSessionSnapshot(song: songs[1], queue: queue, position: 42,
                                               repeatMode: .all, wasPlaying: true)
        let restored = try JSONDecoder().decode(PlaybackSessionSnapshot.self,
                                                from: JSONEncoder().encode(snapshot))
        #expect(restored.song == songs[1])
        #expect(restored.resumePosition == 42)
        #expect(restored.queue == queue)
        #expect(restored.repeatMode == .all)
        var unshuffled = restored.queue
        unshuffled.toggleShuffle(current: restored.song)
        #expect(unshuffled.items == songs)
    }

    @Test("Restored position is clamped to valid media bounds")
    func restoredPositionBounds() {
        let song = fixtures(1)[0]
        for (position, expected) in [(Double.nan, 0.0), (-10.0, 0.0), (1000.0, 180.0)] {
            let saved = PlaybackSessionSnapshot(song: song, queue: PlaybackQueueState(), position: position,
                                                repeatMode: .off, wasPlaying: false)
            #expect(saved.resumePosition == expected)
        }
    }

    @Test("Play Next inserts once immediately after the current song")
    func insertNextIsStableAndDeduplicated() {
        let songs = fixtures(4)
        var state = PlaybackQueueState()
        state.beginInOrder(context: songs)

        state.insertNext(songs[3], after: songs[1])
        #expect(state.items.map(\.id) == ["0", "1", "3", "2"])

        state.insertNext(songs[3], after: songs[1])
        #expect(state.items.map(\.id) == ["0", "1", "3", "2"])
    }

    @Test("Play Last appends once after everything up next")
    func insertLastAppendsAndDeduplicates() {
        let songs = fixtures(5)
        var state = PlaybackQueueState()
        state.beginInOrder(context: Array(songs.prefix(4)))

        state.insertLast(songs[4], after: songs[1])
        #expect(state.items.map(\.id) == ["0", "1", "2", "3", "4"])

        // A song already up next moves to the end instead of appearing twice.
        state.insertLast(songs[2], after: songs[1])
        #expect(state.items.map(\.id) == ["0", "1", "3", "4", "2"])

        // The current song is never moved away from its place.
        state.insertLast(songs[1], after: songs[1])
        #expect(state.items.map(\.id) == ["0", "1", "3", "4", "2"])
    }

    @Test("Play Last stays last when shuffle is turned off")
    func insertLastSurvivesUnshuffle() throws {
        let songs = fixtures(5)
        var state = PlaybackQueueState()
        let selection = state.beginShuffled(
            songs: Array(songs.prefix(4)),
            selecting: { $0[1] },
            shuffling: { Array($0.reversed()) }
        )
        let current = try #require(selection)

        state.insertLast(songs[4], after: current)
        #expect(state.items.last == songs[4])

        state.toggleShuffle(current: current)
        #expect(state.items.map(\.id) == ["0", "1", "2", "3", "4"])
    }

    @Test("Play Last on the final song makes it the next one")
    func insertLastAfterFinalSongChangesAdvance() {
        let songs = fixtures(3)
        var state = PlaybackQueueState()
        state.beginInOrder(context: Array(songs.prefix(2)))
        #expect(state.advance(after: songs[1], repeatMode: .off, autoplayEnabled: true) == .autoplay)

        state.insertLast(songs[2], after: songs[1])
        #expect(state.advance(after: songs[1], repeatMode: .off, autoplayEnabled: true) == .play(songs[2]))
    }

    @Test("Disabling shuffle restores the exact original order")
    func shuffleRestoresOriginalOrder() {
        let songs = fixtures(4)
        var state = PlaybackQueueState()
        state.beginInOrder(context: songs)

        state.toggleShuffle(current: songs[1], shuffling: { Array($0.reversed()) })
        #expect(state.isShuffled)
        #expect(state.items.map(\.id) == ["1", "3", "2", "0"])

        state.toggleShuffle(current: songs[1])
        #expect(!state.isShuffled)
        #expect(state.items == songs)
        #expect(state.originalItems.isEmpty)
    }

    @Test("Repeat and autoplay decisions are explicit queue outcomes")
    func advanceMatrix() {
        let songs = fixtures(2)
        var state = PlaybackQueueState()
        state.beginInOrder(context: songs)

        #expect(state.advance(after: songs[0], repeatMode: .off, autoplayEnabled: false) == .play(songs[1]))
        // Repeat Once replays; continuous repeat advances and wraps the collection.
        #expect(state.advance(after: songs[0], repeatMode: .one, autoplayEnabled: false) == .replayCurrent(songs[0]))
        #expect(state.advance(after: songs[1], repeatMode: .one, autoplayEnabled: true) == .replayCurrent(songs[1]))
        #expect(state.advance(after: songs[0], repeatMode: .all, autoplayEnabled: false) == .play(songs[1]))
        #expect(state.advance(after: songs[1], repeatMode: .all, autoplayEnabled: true) == .play(songs[0]))
        #expect(state.advance(after: songs[1], repeatMode: .off, autoplayEnabled: true) == .autoplay)
        #expect(state.advance(after: songs[1], repeatMode: .off, autoplayEnabled: false) == .stop)
    }

    @Test("Next leaves a song even with repeat on, and never wraps the queue")
    func skipLeavesRepeatedSong() {
        let songs = fixtures(3)
        var state = PlaybackQueueState()
        state.beginInOrder(context: songs)

        #expect(state.skip(after: songs[0], autoplayEnabled: false) == .play(songs[1]))
        #expect(state.skip(after: songs[2], autoplayEnabled: true) == .autoplay)
        #expect(state.skip(after: songs[2], autoplayEnabled: false) == .stop)
    }

    @Test("Previous restarts a song a few seconds in, and goes back at its start")
    func previousRestartsPastThreshold() {
        let songs = fixtures(3)
        var state = PlaybackQueueState()
        state.beginInOrder(context: songs)

        #expect(state.previous(before: songs[1], elapsed: 0) == songs[0])
        #expect(state.previous(before: songs[1], elapsed: 2.9) == songs[0])
        #expect(state.previous(before: songs[1], elapsed: 3.1) == nil)
        #expect(state.previous(before: songs[1], elapsed: 125) == nil)
        #expect(state.previous(before: songs[0], elapsed: 0) == nil)
    }

    @Test("Up Next edits cannot alter played queue entries")
    func upNextEditingPreservesHistory() {
        let songs = fixtures(5)
        var state = PlaybackQueueState()
        state.beginInOrder(context: songs)

        state.moveUpNext(after: songs[1], from: IndexSet(integer: 2), to: 0)
        #expect(state.items.map(\.id) == ["0", "1", "4", "2", "3"])

        state.removeUpNext(after: songs[1], at: IndexSet(integer: 1))
        #expect(state.items.map(\.id) == ["0", "1", "4", "3"])
    }

    @Test("Removing shuffled Up Next songs also removes them from restored order")
    func shuffledRemovalPersistsWhenShuffleIsDisabled() throws {
        let songs = fixtures(4)
        var state = PlaybackQueueState()
        let selection = state.beginShuffled(
            songs: songs,
            selecting: { $0[1] },
            shuffling: { Array($0.reversed()) }
        )
        let current = try #require(selection)

        #expect(state.items.map(\.id) == ["1", "3", "2", "0"])
        state.removeUpNext(after: current, at: IndexSet(integer: 0))
        #expect(state.items.map(\.id) == ["1", "2", "0"])

        state.toggleShuffle(current: current)
        #expect(state.items.map(\.id) == ["0", "1", "2"])
    }

    @Test("Starting a shuffled session retains the source ordering")
    func beginShuffledRetainsSource() throws {
        let songs = fixtures(4)
        var state = PlaybackQueueState()

        let shuffledSelection = state.beginShuffled(
            songs: songs,
            selecting: { $0[2] },
            shuffling: { Array($0.reversed()) }
        )
        let selected = try #require(shuffledSelection)

        #expect(selected == songs[2])
        #expect(state.originalItems == songs)
        #expect(state.items.map(\.id) == ["2", "3", "1", "0"])
    }

    @Test("With shuffle on, a chosen song plays first and the rest of the list follows")
    func choosingASongWithShuffleOn() {
        let songs = fixtures(5)
        var state = PlaybackQueueState()
        state.toggleShuffle(current: nil)

        state.replaceContext(songs, current: songs[2], shuffling: { Array($0.reversed()) })

        #expect(state.items.map(\.id) == ["2", "4", "3", "1", "0"])
        #expect(state.originalItems == songs)
    }

    @Test("Jumping within a shuffled queue keeps its order and restore order")
    func jumpingWithinShuffledQueue() throws {
        let songs = fixtures(5)
        var state = PlaybackQueueState()
        let selection = state.beginShuffled(
            songs: songs,
            selecting: { $0[1] },
            shuffling: { Array($0.reversed()) }
        )
        _ = try #require(selection)
        let shuffled = state.items
        #expect(shuffled.map(\.id) == ["1", "4", "3", "2", "0"])

        // Skipping to a queued song plays it with no new context.
        state.replaceContext([], current: songs[3])
        #expect(state.items == shuffled)
        #expect(state.advance(after: songs[3], repeatMode: .off, autoplayEnabled: false) == .play(songs[2]))
        #expect(state.previous(before: songs[3]) == songs[4])

        state.toggleShuffle(current: songs[3])
        #expect(state.items == songs)
    }

    @Test("Direct song repeat never advances into context or requests autoplay")
    func continuousSingleSongRepeat() throws {
        let songs = fixtures(3)
        var state = PlaybackQueueState()
        state.beginInOrder(context: songs)
        state.selectSingleSong()
        let original = state.items
        for song in songs {
            #expect(state.advance(after: song, repeatMode: .all, autoplayEnabled: true) == .replayCurrent(song))
        }
        #expect(state.items == original)
        let restored = try JSONDecoder().decode(PlaybackQueueState.self, from: JSONEncoder().encode(state))
        #expect(!restored.hasRepeatCollection)
        #expect(restored.advance(after: songs[1], repeatMode: .all, autoplayEnabled: true) == .replayCurrent(songs[1]))
    }

    @Test("Shuffled collections wrap in their existing order without generating songs")
    func repeatShuffledCollection() throws {
        let songs = fixtures(4)
        var state = PlaybackQueueState()
        _ = state.beginShuffled(songs: songs, selecting: { $0[2] }, shuffling: { Array($0.reversed()) })
        let original = state.items
        for (current, next) in zip(original, original.dropFirst() + [original[0]]) {
            #expect(state.advance(after: current, repeatMode: .all, autoplayEnabled: true) == .play(next))
        }
        #expect(state.items == original)
        state.toggleShuffle(current: original[0])
        #expect(state.advance(after: songs.last, repeatMode: .all, autoplayEnabled: false) == .play(songs[0]))
    }

    @Test("Old saved queues retain collection repeat and single-song queues replay")
    func repeatMigration() throws {
        let songs = fixtures(2)
        var state = PlaybackQueueState()
        state.beginInOrder(context: songs)
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(state)) as? [String: Any])
        json.removeValue(forKey: "repeatsCollection")
        let old = try JSONDecoder().decode(PlaybackQueueState.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(old.advance(after: songs[1], repeatMode: .all, autoplayEnabled: true) == .play(songs[0]))
        state.beginInOrder(context: [songs[0]])
        #expect(state.advance(after: songs[0], repeatMode: .all, autoplayEnabled: true) == .replayCurrent(songs[0]))
    }

    @Test("Queue identity survives shuffle, removal and a version-one session round trip")
    func duplicateOccurrenceRoundTrip() throws {
        let songs = fixtures(3)
        var state = PlaybackQueueState()
        state.beginInOrder(context: [songs[0], songs[1], songs[0], songs[2]])
        let first = try #require(state.entry(for: songs[0]))
        let second = try #require(state.upNext(after: songs[0]).dropFirst().first)
        state.selectEntry(second.id)
        state.toggleShuffle(current: songs[0], shuffling: { Array($0.reversed()) })
        #expect(state.items.filter { $0.id == songs[0].id }.count == 2)
        state.toggleShuffle(current: songs[0])
        let restored = try JSONDecoder().decode(PlaybackQueueState.self, from: JSONEncoder().encode(state))
        #expect(restored.previousEntry(before: songs[0])?.song == songs[1])
        #expect(restored.crossfadeEntry(after: songs[0], repeatMode: .all)?.song == songs[2])

        state.selectEntry(first.id)
        #expect(state.removeUpNext(after: songs[0], at: [1]) == [second.id])
        #expect(state.items == songs)

        state.beginInOrder(context: [songs[0], songs[0]])
        let next = try #require(state.nextEntry(after: songs[0], repeatMode: .all))
        #expect(next.id != state.entry(for: songs[0])?.id)
        #expect(state.crossfadeEntry(after: songs[0], repeatMode: .all) == nil)
        #expect(state.advance(after: songs[0], repeatMode: .all, autoplayEnabled: false) == .play(songs[0]))
    }

    @Test("Shuffle pins the exact incoming occurrence even when the collection wraps")
    func shufflePinsIncomingOccurrence() throws {
        let songs = fixtures(3)
        var state = PlaybackQueueState()
        state.beginInOrder(context: [songs[0], songs[1], songs[0], songs[2]])
        let incoming = try #require(state.upNext(after: songs[0]).dropFirst().first)
        state.toggleShuffle(current: songs[2], keepingNext: incoming.id, shuffling: { Array($0.reversed()) })
        #expect(state.items == [songs[2], songs[0], songs[1], songs[0]])
        #expect(state.upNext(after: songs[2]).first?.id == incoming.id)
        state.toggleShuffle(current: songs[2], keepingNext: incoming.id)
        #expect(state.items == [songs[0], songs[1], songs[2], songs[0]])
        #expect(state.upNext(after: songs[2]).first?.id == incoming.id)
    }

    @Test func clearingQueueResetsShuffle() {
        let songs = fixtures(3)
        var state = PlaybackQueueState()
        state.beginInOrder(context: songs)
        state.toggleShuffle(current: songs[0])
        #expect(state.isShuffled)

        state.clear()
        #expect(!state.isShuffled)
        state.replaceContext(songs, current: songs[2])
        #expect(state.items == songs)
    }

    private func fixtures(_ count: Int) -> [Song] {
        (0..<count).map { index in
            Song(
                id: String(index),
                title: "Song \(index)",
                duration: 180,
                absolutePath: nil,
                cloudflareID: nil,
                coverArt: nil,
                originalArtists: ["Artist"],
                coverArtists: nil,
                userUploaded: false
            )
        }
    }
}
