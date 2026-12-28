import Foundation
import MediaPlayer
import Testing
import UIKit
@testable import Twinskaraoke

/// What the player does today when it changes between songs and the radio.
/// The station never answers, so it stays in the state of tuning in.
extension SystemIntentPlaybackTests {
    @Test("The radio replaces the song, its queue and shuffle, but not Repeat")
    func songToRadio() async throws {
        try await withPlayer { player, server in
            player.playShuffled(from: server.songs(3))
            player.repeatMode = .all
            player.seek(to: 0.5)

            tuneIn(player, to: server)

            #expect(player.isRadioMode)
            #expect(player.currentSong == station)
            #expect(player.radioPlayer != nil)
            #expect(!player.isRemotePlaybackCaching)
            #expect(player.queue.isEmpty)
            #expect(!player.isShuffled)
            #expect(player.repeatMode == .all)
            #expect(player.progress == 0)
            expectLoading(player)
            #expect(lockScreen(MPNowPlayingInfoPropertyIsLiveStream) as? Bool == true)
            #expect(lockScreen(MPNowPlayingInfoPropertyElapsedPlaybackTime) == nil)
        }
    }

    @Test("Playing a song leaves the radio")
    func radioToSong() async throws {
        try await withPlayer { player, server in
            let songs = server.songs(2)
            tuneIn(player, to: server)

            player.playInOrder(song: songs[0], context: songs)

            #expect(!player.isRadioMode)
            #expect(player.radioPlayer == nil)
            #expect(!player.radioPlaybackRequested)
            #expect(player.radioArtworkURL == nil)
            #expect(player.currentSong == songs[0])
            #expect(player.queue == songs)
            expectLoading(player)
            #expect(lockScreen(MPNowPlayingInfoPropertyIsLiveStream) as? Bool == false)
        }
    }

    @Test("Play Next and Play Last leave the radio for that song", arguments: [false, true])
    func queueingDuringRadio(last: Bool) async throws {
        try await withPlayer { player, server in
            let song = server.songs(1)[0]
            tuneIn(player, to: server)

            if last { player.playLast(song: song) } else { player.playNext(song: song) }

            #expect(!player.isRadioMode)
            #expect(player.currentSong == song)
            expectLoading(player)
        }
    }

    @Test("Stopping the radio keeps the station, and Play tunes in again")
    func stopAndTuneInAgain() async throws {
        try await withPlayer { player, server in
            tuneIn(player, to: server)

            #expect(player.togglePlayPause())
            expectPaused(player)
            #expect(player.radioPlayer == nil)
            #expect(player.isRadioMode)
            #expect(player.currentSong == station)

            #expect(player.togglePlayPause())
            expectLoading(player)
            #expect(player.radioPlayer != nil)
            #expect(player.isRadioMode)
            #expect(player.currentSong == station)
        }
    }

    @Test("Choosing the station that is on keeps its connection")
    func sameStation() async throws {
        try await withPlayer { player, server in
            tuneIn(player, to: server)
            let connection = try #require(player.radioPlayer)
            tuneIn(player, to: server)
            #expect(player.radioPlayer === connection)
            expectLoading(player)
        }
    }

    @Test("The radio has no next or previous song and no position to seek to")
    func radioIgnoresSongControls() async throws {
        try await withPlayer { player, server in
            tuneIn(player, to: server)
            let connection = try #require(player.radioPlayer)

            player.skipToNext()
            player.playPrevious()
            player.playNextOrRandom()
            player.seek(to: 0.5)

            #expect(player.currentSong == station)
            #expect(player.progress == 0)
            #expect(player.radioPlayer === connection)
            expectLoading(player)
        }
    }

    @Test("The radio isn't saved for the next launch; the song before it is")
    func radioIsNotSaved() async throws {
        try await withPlayer { player, server in
            let song = server.songs(1)[0]
            player.playInOrder(song: song, context: [song])
            try #require(await songSavedOnLeaving() == song.id)

            tuneIn(player, to: server)
            #expect(await songSavedOnLeaving() == song.id)
            player.togglePlayPause()
            #expect(await songSavedOnLeaving() == song.id)
        }
    }

    /// The player saves at once when the app leaves the foreground, and
    /// `load()` waits for that save.
    private func songSavedOnLeaving() async -> String? {
        NotificationCenter.default.post(name: UIApplication.willResignActiveNotification, object: nil)
        await deliverMainQueue()
        return await PlaybackSessionStore.load()?.song.id
    }

    var station: Song {
        Song(
            id: "test-station", title: "Station", duration: 0, absolutePath: nil, cloudflareID: nil, coverArt: nil,
            originalArtists: ["Simulator"], coverArtists: nil, userUploaded: nil
        )
    }

    func tuneIn(_ player: AudioPlayerManager, to server: StalledServer) {
        player.playRadio(streamURL: server.url("live"), song: station, artworkURL: server.url("artwork.png"))
    }
}
