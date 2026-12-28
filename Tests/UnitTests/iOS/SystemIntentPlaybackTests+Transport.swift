import Foundation
import MediaPlayer
import Testing
@testable import Twinskaraoke

/// What the player does today when a song is played, paused, sought, skipped
/// or shuffled, so that a rewrite of the player can be compared against it.
/// Repeat is covered in `SystemIntentPlaybackTests`, the queue's own rules in
/// `PlaybackQueueStateTests`.
extension SystemIntentPlaybackTests {
    // MARK: While a song loads

    @Test("Playing a song queues its list and starts at the beginning")
    func playQueuesTheList() async throws {
        try await withPlayer { player, server in
            let songs = server.songs(3)
            player.playInOrder(song: songs[0], context: songs)
            player.seek(to: 0.5)
            #expect(player.playbackTime == 30)

            player.playInOrder(song: songs[1], context: songs)

            #expect(player.currentSong == songs[1])
            #expect(player.queue == songs)
            #expect(player.upNextEntries.map(\.song) == [songs[2]])
            #expect(player.playbackTime == 0)
            #expect(player.progress == 0)
            #expect(player.playbackDuration == 60)
            expectLoading(player)
        }
    }

    @Test("The lock screen shows the song, its position and whether it is meant to play")
    func lockScreenFollowsTheSong() async throws {
        try await withPlayer { player, server in
            let song = server.songs(1)[0]
            player.playInOrder(song: song, context: [song])
            player.seek(to: 0.5)
            #expect(lockScreen(MPMediaItemPropertyTitle) as? String == "Song 1")
            #expect(lockScreen(MPMediaItemPropertyPlaybackDuration) as? Double == 60)
            #expect(lockScreen(MPNowPlayingInfoPropertyElapsedPlaybackTime) as? Double == 30)
            #expect(lockScreen(MPNowPlayingInfoPropertyPlaybackRate) as? Double == 1)

            player.togglePlayPause()
            #expect(lockScreen(MPNowPlayingInfoPropertyElapsedPlaybackTime) as? Double == 30)
            #expect(lockScreen(MPNowPlayingInfoPropertyPlaybackRate) as? Double == 0)
        }
    }

    @Test("Pausing a loading song keeps its position, and Play carries on from there")
    func pauseWhileLoading() async throws {
        try await withPlayer { player, server in
            let song = server.songs(1)[0]
            player.playInOrder(song: song, context: [song])
            player.seek(to: 0.5)

            #expect(player.togglePlayPause())
            expectPaused(player)
            #expect(player.currentSong == song)
            #expect(player.playbackTime == 30)

            #expect(player.togglePlayPause())
            expectLoading(player)
            #expect(player.playbackTime == 30)
        }
    }

    @Test("A seek stops short of the end, so that it doesn't end the song", arguments: [
        (fraction: 0.0, position: 0.0), (0.25, 15), (1, 58.5),
    ])
    func seekPosition(fraction: Double, position: TimeInterval) async throws {
        try await withPlayer { player, server in
            let song = server.songs(1)[0]
            player.playInOrder(song: song, context: [song])
            player.seek(to: fraction)
            #expect(player.playbackTime == position)
        }
    }

    @Test("A seek outside the song is ignored", arguments: [-0.1, 1.1, .nan, .infinity])
    func invalidSeek(fraction: Double) async throws {
        try await withPlayer { player, server in
            let song = server.songs(1)[0]
            player.playInOrder(song: song, context: [song])
            player.seek(to: 0.5)
            player.seek(to: fraction)
            #expect(player.playbackTime == 30)
            #expect(player.progress == 0.5)
        }
    }

    @Test("Previous restarts a song under way, then goes back, and stays on the first one")
    func previous() async throws {
        try await withPlayer { player, server in
            let songs = server.songs(3)
            player.playInOrder(song: songs[1], context: songs)
            player.seek(to: 0.5)

            player.playPrevious()
            #expect(player.currentSong == songs[1])
            #expect(player.playbackTime == 0)

            player.playPrevious()
            #expect(player.currentSong == songs[0])

            player.playPrevious()
            #expect(player.currentSong == songs[0])
            #expect(player.playbackTime == 0)
            #expect(player.queue == songs)
            expectLoading(player)
        }
    }

    @Test("Next plays the next song even while paused")
    func nextWhilePaused() async throws {
        try await withPlayer { player, server in
            let songs = server.songs(2)
            player.playInOrder(song: songs[0], context: songs)
            player.togglePlayPause()

            player.skipToNext()

            #expect(player.currentSong == songs[1])
            expectLoading(player)
        }
    }

    @Test("Turning shuffle off restores the order and leaves the song alone")
    func shuffleAndBack() async throws {
        try await withPlayer { player, server in
            let songs = server.songs(8)
            player.playShuffled(from: songs)
            let playing = try #require(player.currentSong)
            #expect(player.isShuffled)
            #expect(player.queue.first == playing)
            #expect(Set(player.queue.map(\.id)) == Set(songs.map(\.id)))
            #expect(player.queue.count == songs.count)
            player.seek(to: 0.5)

            player.toggleShuffle()

            #expect(!player.isShuffled)
            #expect(player.queue == songs)
            #expect(player.currentSong == playing)
            #expect(player.playbackTime == 30)
            expectLoading(player)
        }
    }

    @Test("A song picked with shuffle on plays first, with its whole list after it")
    func pickWithShuffleOn() async throws {
        try await withPlayer { player, server in
            let songs = server.songs(8)
            player.playShuffled(from: server.songs(2))

            player.play(song: songs[5], context: songs)

            #expect(player.isShuffled)
            #expect(player.currentSong == songs[5])
            #expect(player.queue.first == songs[5])
            #expect(Set(player.queue.map(\.id)) == Set(songs.map(\.id)))
            player.toggleShuffle()
            #expect(player.queue == songs)
            #expect(player.upNextEntries.map(\.song) == Array(songs[6...]))
        }
    }

    // MARK: With sound

    @Test(
        "Pause holds the position of a playing song, and Play carries on from it",
        .enabled(if: audioOutputAvailable, "Needs an audio output device.")
    )
    func pauseAndResume() async throws {
        try await withPlayer { player, _ in
            let song = try cachedSong(index: 0)
            defer { AudioCacheStore.removeSongCache(for: song.id) }
            player.playInOrder(song: song, context: [song])
            try await waitForPlayback { player.loadedEngine?.hasPlayableMainMedia == true }
            player.seek(to: 0.5)
            try await waitForPlayback { player.playbackTime > 30.2 }

            player.togglePlayPause()
            expectPaused(player)
            let paused = player.playbackTime
            #expect((30.2 ..< 35).contains(paused))
            // The player reports the position it stored, so ask the engine
            // whether the sound stopped, too.
            let engine = try #require(player.loadedEngine)
            let enginePosition = engine.currentTime
            try await Task.sleep(for: .milliseconds(500))
            #expect(!engine.isPlaying)
            #expect(!engine.isEngineRunning)
            #expect(engine.currentTime == enginePosition)
            #expect(player.playbackTime == paused)

            player.togglePlayPause()
            #expect(player.isPlaying)
            #expect(player.playbackTime < paused + 0.4)
            try await waitForPlayback { player.playbackTime > paused + 0.2 }
        }
    }

    @Test(
        "A song that ends starts the next one, and the last one stops ready to start over",
        .enabled(if: audioOutputAvailable, "Needs an audio output device.")
    )
    func songsEnd() async throws {
        try await withPlayer { player, _ in
            let songs = try (0 ..< 2).map { try cachedSong(index: $0) }
            defer { for song in songs { AudioCacheStore.removeSongCache(for: song.id) } }
            player.playInOrder(song: songs[0], context: songs)
            try await waitForPlayback { player.loadedEngine?.hasPlayableMainMedia == true }
            player.seek(to: 1)
            try await waitForPlayback { player.currentSong?.id == songs[1].id }
            #expect(player.isPlaying)
            #expect(player.playbackTime < 5)

            try await waitForPlayback { player.loadedEngine?.hasPlayableMainMedia == true }
            player.seek(to: 1)
            try await waitForPlayback { !player.isPlaying }
            expectPaused(player)
            #expect(player.currentSong?.id == songs[1].id)

            player.togglePlayPause()
            #expect(player.isPlaying)
            try await waitForPlayback { player.loadedEngine?.hasPlayableMainMedia == true }
            #expect(player.playbackTime < 5)
        }
    }

    // MARK: Checks

    func expectLoading(_ player: AudioPlayerManager, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(player.isPlaybackRequested, sourceLocation: sourceLocation)
        #expect(player.isBuffering, sourceLocation: sourceLocation)
        #expect(!player.isPlaying, sourceLocation: sourceLocation)
        #expect(player.loadFailure == nil, sourceLocation: sourceLocation)
    }

    func expectPaused(_ player: AudioPlayerManager, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(!player.isPlaybackRequested, sourceLocation: sourceLocation)
        #expect(!player.isBuffering, sourceLocation: sourceLocation)
        #expect(!player.isPlaying, sourceLocation: sourceLocation)
    }

    func lockScreen(_ key: String) -> Any? {
        MPNowPlayingInfoCenter.default().nowPlayingInfo?[key]
    }
}
