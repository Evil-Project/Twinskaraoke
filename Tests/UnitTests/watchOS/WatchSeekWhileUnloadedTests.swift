import AVFoundation
import Foundation
import Synchronization
import Testing
@testable import Twinskaraoke_Watch_App

/// The watch remembers where a song that isn't loaded has to start: after the
/// iPhone handed it over, and after the media services were reset. A seek made
/// before the song has loaded replaces that position.
@Suite("Watch seek while nothing is loaded")
@MainActor
struct WatchSeekWhileUnloadedTests {
    @Test("A handed-over song starts at the seek made before it loaded")
    func seekAfterHandover() throws {
        let fixture = Fixture()
        defer { fixture.manager.stopForOutputTransfer() }
        fixture.handOver(at: 10)

        fixture.manager.seek(to: 30)

        #expect(fixture.manager.currentTime == 30)
        #expect(try fixture.startPosition() == 30)
    }

    @Test("Without a seek, a handed-over song starts where the iPhone was")
    func handoverWithoutSeek() throws {
        let fixture = Fixture()
        defer { fixture.manager.stopForOutputTransfer() }
        fixture.handOver(at: 10)

        #expect(try fixture.startPosition() == 10)
    }

    @Test("After a media services reset, a song starts at the seek made since")
    func seekAfterMediaServicesReset() throws {
        let fixture = Fixture()
        defer { fixture.manager.stopForOutputTransfer() }
        try fixture.reset(at: 20)

        fixture.manager.seek(to: 30)

        #expect(try fixture.startPosition() == 30)
    }

    @Test("A seek counts after a reset at the very start of a song")
    func seekAfterResetAtTheStart() throws {
        let fixture = Fixture()
        defer { fixture.manager.stopForOutputTransfer() }
        fixture.handOver(at: 0)
        #expect(try fixture.startPosition() == 0)
        fixture.manager.duration = 60
        fixture.manager.handleMediaServicesReset()

        fixture.manager.seek(to: 30)

        #expect(try fixture.startPosition() == 30)
    }

    @Test("A seek to the start beats the position saved at a reset")
    func seekToTheStart() throws {
        let fixture = Fixture()
        defer { fixture.manager.stopForOutputTransfer() }
        try fixture.reset(at: 20)
        fixture.handOver(at: 10)

        fixture.manager.seek(to: 0)

        #expect(try fixture.startPosition() == 0)
    }

    @Test("A later handover at the start beats an earlier seek")
    func handoverAtTheStartAfterSeek() throws {
        let fixture = Fixture()
        defer { fixture.manager.stopForOutputTransfer() }
        try fixture.reset(at: 20)
        fixture.manager.seek(to: 30)
        fixture.handOver(at: 0)

        #expect(try fixture.startPosition() == 0)
    }

    @Test("A seek in another song leaves the position saved at a reset alone")
    func seekInAnotherSong() throws {
        let fixture = Fixture()
        defer { fixture.manager.stopForOutputTransfer() }
        try fixture.reset(at: 20)
        fixture.handOver(at: 10, songID: "watch-seek-test-other")

        fixture.manager.seek(to: 30)

        #expect(try fixture.startPosition(playing: Fixture.song()) == 20)
    }

    @MainActor
    private final class Fixture {
        private var players: [RecordingPlayer] = []
        private(set) lazy var manager = AudioManager(
            audioSession: WatchAudioSessionCoordinator(activate: { $0(.success(())) }, deactivate: { $0(true) }),
            canPlayLocally: { true },
            makePlayer: { [weak self] _ in
                let player = RecordingPlayer()
                self?.players.append(player)
                return player
            }
        )

        static func song(id: String = "watch-seek-test") -> Song {
            Song(
                id: id, title: "Seek", duration: 60,
                absolutePath: "https://example.invalid/\(id).mp3", cloudflareID: nil, coverArt: nil,
                originalArtists: ["Artist"], coverArtists: ["Artist"], userUploaded: nil
            )
        }

        func handOver(at position: Double, songID: String = "watch-seek-test") {
            let song = Self.song(id: songID)
            manager.applyCompanionSnapshot(CompanionPlayback.Snapshot(
                sessionID: UUID(), revision: 1, owner: .watch, song: song, queue: [song], isPlaying: false,
                isRadio: false, position: position, duration: 60, isShuffled: false, repeatSetting: .off,
                updatedAt: .now
            ))
        }

        /// Plays the song up to `position`, where the media services reset.
        func reset(at position: Double) throws {
            handOver(at: 10)
            #expect(try startPosition() == 10)
            // What the player reports while the song plays.
            manager.currentTime = position
            manager.duration = 60
            manager.handleMediaServicesReset()
        }

        /// Presses Play, or picks `song`, and returns where the player built
        /// for it starts.
        func startPosition(playing song: Song? = nil) throws -> Double {
            let earlier = players.count
            if let song { manager.play(song: song) } else { manager.togglePlayPause() }
            try #require(players.count == earlier + 1)
            return players[earlier].soughtTo ?? 0
        }
    }
}

/// Notes the last seek. It never gets the item, so nothing is downloaded and
/// the test doesn't depend on whether this machine can play audio.
private nonisolated final class RecordingPlayer: AVPlayer {
    private let target = Mutex<Double?>(nil)
    var soughtTo: Double? { target.withLock { $0 } }

    override func seek(to time: CMTime) {
        target.withLock { $0 = time.seconds }
    }
}
