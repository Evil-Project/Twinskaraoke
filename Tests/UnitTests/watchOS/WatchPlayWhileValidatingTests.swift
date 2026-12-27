import AVFoundation
import Foundation
import Testing
@testable import Twinskaraoke_Watch_App

/// A song in the audio cache is checked before it plays. Pause and Play during
/// that check start a second one, and only the latest may build a player: the
/// first player takes the handed-over position with it.
@Suite("Watch Play while a cached song is being checked")
@MainActor
struct WatchPlayWhileValidatingTests {
    @Test("A cached song starts where the iPhone was")
    func singlePlay() async throws {
        let fixture = try Fixture()
        defer { fixture.cleanUp() }
        fixture.handOver(at: 10)

        fixture.manager.togglePlayPause()

        try await fixture.waitForPlayers()
        #expect(fixture.starts == [10])
        #expect(fixture.playedCachedFile)
    }

    @Test("Pause and Play during the check keep the handed-over position")
    func pauseAndPlay() async throws {
        let fixture = try Fixture()
        defer { fixture.cleanUp() }
        fixture.handOver(at: 10)

        fixture.manager.togglePlayPause()
        fixture.manager.togglePlayPause()
        fixture.manager.togglePlayPause()

        try await fixture.waitForPlayers()
        #expect(fixture.starts == [10])
        #expect(fixture.playedCachedFile)
    }

    /// The radio reports the ID of the song on air, which can be this one.
    @Test("Tuning in to the radio drops the check of the same song")
    func radioDuringCheck() async throws {
        let fixture = try Fixture()
        defer { fixture.cleanUp() }
        fixture.handOver(at: 10)

        fixture.manager.togglePlayPause()
        fixture.tuneIn()

        // The radio's own player isn't built by `makePlayer`.
        try await ContinuousClock().sleep(for: .milliseconds(500))
        #expect(fixture.starts.isEmpty)
    }

    @MainActor
    private final class Fixture {
        private let songID = "watch-validating-\(UUID().uuidString)"
        private let cachedFile: URL
        private var players: [RecordingPlayer] = []
        private var urls: [URL?] = []
        private(set) lazy var manager = AudioManager(
            audioSession: WatchAudioSessionCoordinator(activate: { $0(.success(())) }, deactivate: { $0(true) }),
            canPlayLocally: { true },
            makePlayer: { [weak self] item in
                let player = RecordingPlayer()
                self?.players.append(player)
                self?.urls.append((item.asset as? AVURLAsset)?.url)
                return player
            }
        )

        /// Where each player built so far starts.
        var starts: [Double] { players.map { $0.soughtTo ?? 0 } }
        /// Not by name alone: the streamed song has the same one.
        var playedCachedFile: Bool {
            urls.allSatisfy { $0?.isFileURL == true && $0?.lastPathComponent == cachedFile.lastPathComponent }
        }

        init() throws {
            let caches = try #require(FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first)
            let folder = caches.appendingPathComponent("AudioCache")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            cachedFile = folder.appendingPathComponent("\(songID).mp3")
            let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 8000, channels: 1))
            let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 8000))
            buffer.frameLength = 8000
            let audio = folder.appendingPathComponent("\(songID).wav")
            try AVAudioFile(forWriting: audio, settings: format.settings).write(from: buffer)
            try FileManager.default.moveItem(at: audio, to: cachedFile)
        }

        private var song: Song {
            Song(
                id: songID, title: "Cached", duration: 60,
                absolutePath: "https://example.invalid/\(songID).mp3", cloudflareID: nil, coverArt: nil,
                originalArtists: ["Artist"], coverArtists: ["Artist"], userUploaded: nil
            )
        }

        /// The stream is a local file, so the test needs no network.
        func tuneIn() {
            manager.playRadio(streamURL: cachedFile, song: song, artworkURL: nil)
        }

        func handOver(at position: Double) {
            manager.applyCompanionSnapshot(CompanionPlayback.Snapshot(
                sessionID: UUID(), revision: 1, owner: .watch, song: song, queue: [song], isPlaying: false,
                isRadio: false, position: position, duration: 60, isShuffled: false, repeatSetting: .off,
                updatedAt: .now
            ))
        }

        /// Waits for the first player, then until no other one has followed
        /// for half a second.
        func waitForPlayers() async throws {
            let clock = ContinuousClock()
            let deadline = clock.now.advanced(by: .seconds(10))
            while players.isEmpty, clock.now < deadline { try await clock.sleep(for: .milliseconds(10)) }
            try #require(!players.isEmpty)
            var seen = 0
            while seen < players.count, clock.now < deadline {
                seen = players.count
                try await clock.sleep(for: .milliseconds(500))
            }
        }

        func cleanUp() {
            manager.stopForOutputTransfer()
            try? FileManager.default.removeItem(at: cachedFile)
        }
    }
}
