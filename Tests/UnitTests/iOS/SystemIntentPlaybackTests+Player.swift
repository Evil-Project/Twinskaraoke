import AVFoundation
import Foundation
import Testing
@testable import Twinskaraoke

/// What the tests of the shared player share: an empty player to start from,
/// and songs that keep loading.
extension SystemIntentPlaybackTests {
    /// Runs `body` on the shared player. It starts and ends empty, with the
    /// audio session active so that Play takes effect at once, and with
    /// everything off that would change songs or call the server by itself.
    func withPlayer(_ body: (AudioPlayerManager, StalledServer) async throws -> Void) async throws {
        let player = AudioPlayerManager.shared
        let server = try StalledServer()
        let reporter = player.playCountReporter
        let settings = (player.aiEnabled, player.autoplayEnabled, player.autoMixEnabled, player.crossfadeEnabled)
        let (send, readToken) = (reporter.send, reporter.readToken)
        defer {
            server.removeCaches()
            (reporter.send, reporter.readToken) = (send, readToken)
            (player.aiEnabled, player.autoplayEnabled, player.autoMixEnabled, player.crossfadeEnabled) = settings
        }
        reporter.send = { _ in }
        reporter.readToken = { nil }
        (player.aiEnabled, player.autoplayEnabled) = (false, false)
        (player.autoMixEnabled, player.crossfadeEnabled) = (false, false)

        try await empty(player)
        do {
            try await body(player, server)
        } catch {
            try await empty(player)
            throw error
        }
        try await empty(player)
    }

    private func empty(_ player: AudioPlayerManager) async throws {
        player.sleepTimer.cancel()
        player.stopRadioPlayback()
        reset(player)
        if player.isShuffled { player.toggleShuffle() }
        player.replaceCompanionQueue([])
        player.repeatMode = .off
        player.progress = 0
        // The song is gone, so this takes it off the lock screen.
        player.updateNowPlayingInfo(reloadArtwork: false)
        // The other tests expect Play to work at once, too.
        try await waitForPlayback {
            player.audioSessionController.performWhenReady({}, replacingPending: true)
        }
    }
}

/// A server on this machine that accepts connections and never answers.
/// Whatever is loaded from it keeps loading, so a test can look at the player
/// in that state without audio hardware and without reaching a real server.
@MainActor
final class StalledServer {
    private let descriptor: Int32
    private let address: URL
    private var songIDs: [String] = []

    init() throws {
        func check(_ result: Int32) throws {
            guard result >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        }
        let descriptor = socket(AF_INET, SOCK_STREAM, 0)
        try check(descriptor)
        self.descriptor = descriptor
        var isReady = false
        defer { if !isReady { close(descriptor) } } // `deinit` doesn't run then.
        // Port 0 asks the system for a free one, which it writes back.
        var socketAddress = sockaddr_in()
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        socketAddress.sin_len = UInt8(length)
        socketAddress.sin_family = sa_family_t(AF_INET)
        socketAddress.sin_addr.s_addr = inet_addr("127.0.0.1")
        let port = try withUnsafeMutablePointer(to: &socketAddress) { pointer in
            try pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { generic in
                try check(bind(descriptor, generic, length))
                try check(listen(descriptor, 16))
                try check(getsockname(descriptor, generic, &length))
            }
            return UInt16(bigEndian: pointer.pointee.sin_port)
        }
        address = try #require(URL(string: "https://127.0.0.1:\(port)"))
        isReady = true
    }

    deinit {
        close(descriptor)
    }

    func url(_ path: String) -> URL {
        address.appending(path: path)
    }

    /// One-minute songs that never finish loading.
    func songs(_ count: Int) -> [Song] {
        (1 ... count).map { number in
            let id = "stalled-\(UUID().uuidString)"
            songIDs.append(id)
            return Song(
                id: id, title: "Song \(number)", duration: 60, absolutePath: url("\(id).wav").absoluteString,
                cloudflareID: nil, coverArt: nil, originalArtists: ["Simulator"], coverArtists: ["Simulator"],
                userUploaded: nil
            )
        }
    }

    /// Loading a song creates its cache folder.
    func removeCaches() {
        for id in songIDs { AudioCacheStore.removeSongCache(for: id) }
    }
}
