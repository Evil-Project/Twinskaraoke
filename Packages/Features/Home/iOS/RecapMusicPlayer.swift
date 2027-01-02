import AVFoundation
import Foundation
import Observation

/// Plays a recap's covers in order, each in full, then starts over.
///
/// It runs apart from the app's music player, like the Bandle clip and the
/// video player: it pauses the app's music before it plays, and pauses itself
/// when that music starts again. Changing slides never touches it.
@MainActor
@Observable
final class RecapMusicPlayer {
    private(set) var isMuted = false
    /// Which track is loaded; for tests.
    private(set) var trackIndex: Int

    @ObservationIgnored private let tracks: [URL]
    @ObservationIgnored private let player = AVPlayer()
    @ObservationIgnored private let notificationCenter: NotificationCenter
    @ObservationIgnored private let pauseAppPlayback: @MainActor () -> Void
    @ObservationIgnored private var itemObservers: [NSObjectProtocol] = []
    @ObservationIgnored private var statusObservation: NSKeyValueObservation?
    @ObservationIgnored private var appAudioObserver: NSObjectProtocol?
    @ObservationIgnored private var hasStarted = false
    /// Wants to play, also while muted. Readable for tests.
    @ObservationIgnored private(set) var isRunning = false
    /// Stopped only because the app left the foreground. Readable for tests.
    @ObservationIgnored private(set) var isSuspended = false
    @ObservationIgnored private var failures = 0
    @ObservationIgnored private var fading: Task<Void, Never>?

    init(
        tracks: [URL],
        startIndex: Int = 0,
        level: Double = 0.5,
        notificationCenter: NotificationCenter = .default,
        pauseAppPlayback: @escaping @MainActor () -> Void = { AudioPlayerManager.shared.pauseIfPlaying() }
    ) {
        self.tracks = tracks
        trackIndex = tracks.indices.contains(startIndex) ? startIndex : 0
        self.notificationCenter = notificationCenter
        self.pauseAppPlayback = pauseAppPlayback
        player.volume = Float(level)
        appAudioObserver = notificationCenter.addObserver(
            forName: MediaPlaybackCoordinator.audioWillPlay, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.stop() }
        }
    }

    isolated deinit {
        player.pause()
        fading?.cancel()
        statusObservation?.invalidate()
        itemObservers.forEach(notificationCenter.removeObserver)
        if let appAudioObserver { notificationCenter.removeObserver(appAudioObserver) }
    }

    var hasTracks: Bool { !tracks.isEmpty }

    /// Starts, or carries on after `stop()`.
    func start() {
        guard hasTracks else { return }
        hasStarted = true
        isRunning = true
        isSuspended = false
        // A failed item can't play again, so it is loaded afresh.
        if player.currentItem == nil || player.currentItem?.status == .failed {
            failures = 0
            load(trackIndex)
        }
        playIfAllowed()
    }

    /// Pauses where it is.
    func stop() {
        isRunning = false
        isSuspended = false
        player.pause()
    }

    /// Pauses while the app is in the background.
    func suspend() {
        guard isRunning else { return }
        stop()
        isSuspended = true
    }

    /// Carries on after `suspend()`, unless the listener's own music took over
    /// in the meantime, which stops this player.
    func resume() {
        guard isSuspended else { return }
        start()
    }

    /// Makes room for voices, or takes it back, over about half a second.
    func fade(to level: Double) {
        fading?.cancel()
        let target = Float(level)
        fading = Task { [weak self] in
            while let self, abs(target - player.volume) > 0.02 {
                player.volume += target > player.volume ? 0.02 : -0.02
                do { try await Task.sleep(for: .milliseconds(30)) } catch { return }
            }
            self?.player.volume = target
        }
    }

    func toggleMuted() {
        isMuted.toggle()
        if isMuted {
            player.pause()
        } else if hasStarted {
            start()
        }
    }

    /// Moves on when a track ends. Internal for tests.
    func trackEnded() {
        failures = 0
        advance()
    }

    /// Skips a track that can't play, unless none of them can.
    func trackFailed() {
        failures += 1
        guard failures < tracks.count else {
            stop()
            return
        }
        advance()
    }

    private func advance() {
        load((trackIndex + 1) % tracks.count)
        playIfAllowed()
    }

    private func playIfAllowed() {
        guard isRunning, !isMuted, hasTracks else { return }
        pauseAppPlayback()
        player.play()
    }

    private func load(_ index: Int) {
        trackIndex = index
        itemObservers.forEach(notificationCenter.removeObserver)
        let item = AVPlayerItem(url: tracks[index])
        itemObservers = [
            notificationCenter.addObserver(
                forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.player.currentItem === item else { return }
                    self.trackEnded()
                }
            },
            notificationCenter.addObserver(
                forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main
            ) { [weak self] _ in
                Task { @MainActor in self?.fail(item) }
            },
        ]
        statusObservation = item.observe(\.status) { [weak self] item, _ in
            guard item.status == .failed else { return }
            Task { @MainActor in self?.fail(item) }
        }
        player.replaceCurrentItem(with: item)
    }

    private func fail(_ item: AVPlayerItem) {
        guard player.currentItem === item else { return }
        DebugLogger.log("Recap track failed: \(item.error.map(String.init(describing:)) ?? "unknown")", category: .playback)
        trackFailed()
    }
}
