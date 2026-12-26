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
        fixture.handOver(at: 10)
        #expect(try fixture.startPosition() == 10)
        // What the player reports while the song plays.
        fixture.manager.currentTime = 20
        fixture.manager.duration = 60
        fixture.manager.handleMediaServicesReset()

        fixture.manager.seek(to: 30)

        #expect(try fixture.startPosition() == 30)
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

        func handOver(at position: Double) {
            let song = Song(
                id: "watch-seek-test", title: "Seek", duration: 60,
                absolutePath: "https://example.invalid/watch-seek-test.mp3", cloudflareID: nil, coverArt: nil,
                originalArtists: ["Artist"], coverArtists: ["Artist"], userUploaded: nil
            )
            manager.applyCompanionSnapshot(CompanionPlayback.Snapshot(
                sessionID: UUID(), revision: 1, owner: .watch, song: song, queue: [song], isPlaying: false,
                isRadio: false, position: position, duration: 60, isShuffled: false, repeatSetting: .off,
                updatedAt: .now
            ))
        }

        /// Presses Play and returns where the player built for it starts.
        func startPosition() throws -> Double {
            let earlier = players.count
            manager.togglePlayPause()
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
