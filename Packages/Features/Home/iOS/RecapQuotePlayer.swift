import AVFoundation
import Foundation
import Observation

/// Plays the recap's quote videos one after the other, with the next one
/// already loading.
@MainActor
@Observable
final class RecapQuotePlayer {
    private(set) var index = 0
    /// The video of the current quote.
    private(set) var player: AVPlayer?
    /// The quotes are over.
    private(set) var isFinished = false

    @ObservationIgnored private let quotes: [KaraokeSiteRecap.Quote]
    @ObservationIgnored private var players: [Int: AVPlayer] = [:]
    @ObservationIgnored private var progress = RecapQuoteProgress(length: 0)
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var isPaused = false
    @ObservationIgnored private var isMuted = false

    init(quotes: [KaraokeSiteRecap.Quote]) { self.quotes = quotes }

    isolated deinit { ticker?.cancel() }

    func start() {
        stop()
        guard !quotes.isEmpty else { return }
        isPaused = false
        isFinished = false
        open(0)
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
                self?.tick()
            }
        }
    }

    func stop() {
        ticker?.cancel()
        ticker = nil
        players.values.forEach { $0.pause() }
        players = [:]
        player = nil
    }

    func setPaused(_ paused: Bool) {
        isPaused = paused
        if paused { player?.pause() } else if let player, !isFinished, !isOver(player) { player.play() }
    }

    func setMuted(_ muted: Bool) {
        isMuted = muted
        players.values.forEach { $0.isMuted = muted }
    }

    private func tick() {
        guard !isPaused, let player else { return }
        let failed = player.currentItem.map { $0.status == .failed } ?? true
        switch progress.advance(by: 0.1, position: player.currentTime().seconds, hasEnded: isOver(player), hasFailed: failed) {
        case .wait: break
        case .hold: player.pause()
        case .next:
            player.pause()
            players[index] = nil
            if index + 1 < quotes.count { open(index + 1) } else {
                ticker?.cancel()
                isFinished = true
            }
        }
    }

    private func open(_ quote: Int) {
        index = quote
        progress = RecapQuoteProgress(length: quotes[quote].seconds)
        player = prepared(quote)
        player?.play()
        if quote + 1 < quotes.count { _ = prepared(quote + 1) }
    }

    private func prepared(_ quote: Int) -> AVPlayer {
        if let ready = players[quote] { return ready }
        let player = URL(string: quotes[quote].videoUrl).map(AVPlayer.init(url:)) ?? AVPlayer()
        player.volume = 0.8
        player.isMuted = isMuted
        player.allowsExternalPlayback = false
        player.currentItem?.preferredForwardBufferDuration = 20
        players[quote] = player
        return player
    }

    private func isOver(_ player: AVPlayer) -> Bool {
        guard let item = player.currentItem, item.duration.isNumeric else { return false }
        return player.currentTime() >= item.duration
    }
}
