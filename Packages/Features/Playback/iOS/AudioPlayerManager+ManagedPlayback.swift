import AVFoundation
import Foundation

enum ManagedAVPlayerKind {
    case radio, stream
}

extension AudioPlayerManager {
    var usesAirPlaySongPlayer: Bool { airPlaySamples != nil }

    func startAirPlaySamples(_ url: URL, position: TimeInterval) {
        cancelPendingTransitionWork()
        loadedEngine?.stop()
        let samples = AirPlaySampleSession(mixingEnabled: crossfadeEnabled || autoMixEnabled) { [weak self] event in
            self?.handleAirPlaySampleEvent(event)
        } onTime: { [weak self] time, plan in
            self?.updateAirPlaySampleTime(time, promoting: plan)
        }
        airPlaySamples = samples
        streamPlaybackRequested = true
        lastKnownPlaybackTime = position
        setPlaybackState(playing: false, buffering: true, reloadArtwork: true, reason: "airPlaySamples.start")
        samples.loadSong(url, at: position, autoplay: true)
    }

    private func updateAirPlaySampleTime(_ time: Double, promoting plan: TransitionCoordinator.TransitionPlan?) {
        guard let samples = airPlaySamples else { return }
        if let pending = samples.pendingPlan, samples.isOverlapping {
            transitionCoordinator.beginPreparedTransition(pending)
        }
        if let plan { finishTrackTransition(plan, preservingAirPlayPlayer: true) }
        lastKnownPlaybackTime = time
        if playbackDuration > 0 { progress = min(1, time / playbackDuration) }
        updateNowPlayingElapsed(time)
    }

    private func handleAirPlaySampleEvent(_ event: AirPlaySampleRenderer.Event) {
        guard let samples = airPlaySamples else { return }
        switch event {
        case .playing:
            guard streamPlaybackRequested else { return }
            setPlaybackState(playing: true, buffering: false, reason: "airPlaySamples.playing")
        case .failed:
            lastKnownPlaybackTime = samples.position
            stopStreamPlayer()
            cancelPendingTransitionWork()
            reportLoadFailure(.unavailable)
            setPlaybackState(playing: false, buffering: false, reason: "airPlaySamples.failed")
        case .ended:
            guard streamPlaybackRequested else { return }
            if handlePrematurePlaybackEndIfNeeded(source: "AirPlay samples") { return }
            if sleepTimer.consumeEndOfSong() {
                pauseCurrentPlayback(source: "airPlaySamples.endOfSong")
            } else {
                streamPlaybackRequested = false
                playNextOrRandom()
            }
        }
    }

    /// False once the current song has played to its end. `isPlaying` doesn't
    /// tell: it stays true while Autoplay looks for the next song.
    var hasUnfinishedSong: Bool {
        if isRemotePlaybackCaching { return true }
        if streamPlayer != nil || airPlaySamples != nil { return streamPlaybackRequested }
        return loadedEngine?.hasUnfinishedMedia == true
    }

    func observeManagedPlayer(
        _ player: AVPlayer,
        item: AVPlayerItem,
        kind: ManagedAVPlayerKind
    ) {
        let statusHandler: (AVPlayerItem.Status) -> Void = { [weak self, weak player, weak item] status in
            guard let self, let player, let item else { return }
            handleManagedItemStatus(status, player: player, item: item, kind: kind)
        }
        let stateHandler: () -> Void = { [weak self, weak player] in
            guard let self, let player else { return }
            refreshManagedPlayerState(player, kind: kind)
        }

        let observations = ManagedAVPlayerObservation.observe(player: player, item: item, onStatus: statusHandler, onState: stateHandler)
        switch kind {
        case .radio: radioPlayerCancellables = observations
        case .stream: streamPlayerCancellables = observations
        }
    }

    private func handleManagedItemStatus(
        _ status: AVPlayerItem.Status,
        player: AVPlayer,
        item: AVPlayerItem,
        kind: ManagedAVPlayerKind
    ) {
        guard isCurrentManagedPlayer(player, kind: kind), player.currentItem === item else { return }
        switch status {
        case .readyToPlay:
            refreshManagedPlayerState(player, kind: kind)
        case .failed:
            handleManagedPlayerFailure(player: player, item: item, kind: kind)
        case .unknown:
            refreshManagedPlayerState(player, kind: kind)
        @unknown default:
            refreshManagedPlayerState(player, kind: kind)
        }
    }

    func refreshManagedPlayerState(_ player: AVPlayer, kind: ManagedAVPlayerKind) {
        guard isCurrentManagedPlayer(player, kind: kind) else { return }
        guard let item = player.currentItem else {
            setPlaybackState(playing: false, buffering: false, reason: "managed.\(kind).noItem")
            return
        }
        if item.status == .failed {
            handleManagedPlayerFailure(player: player, item: item, kind: kind)
            return
        }
        let playbackRequested = playbackRequested(for: kind)
        guard playbackRequested else {
            setPlaybackState(playing: false, buffering: false, reason: "managed.\(kind).notRequested")
            return
        }
        if player.timeControlStatus == .playing {
            setPlaybackState(playing: true, buffering: false, reason: "managed.\(kind).playing")
        } else {
            setPlaybackState(playing: false, buffering: true, reason: "managed.\(kind).buffering")
        }
    }

    func handleManagedPlayerFailure(
        player: AVPlayer,
        item: AVPlayerItem,
        kind: ManagedAVPlayerKind
    ) {
        guard isCurrentManagedPlayer(player, kind: kind), player.currentItem === item else { return }
        let message = item.error?.localizedDescription
            ?? player.error?.localizedDescription
            ?? "unknown error"
        switch kind {
        case .radio:
            DebugLogger.log("Radio AVPlayer failed: \(message)", category: .playback)
            radioPlaybackRequested = false
        case .stream:
            DebugLogger.log("Stream AVPlayer failed: \(message)", category: .playback)
            streamPlaybackRequested = false
        }
        setPlaybackState(playing: false, buffering: false, reason: "managed.\(kind).failure")
    }

    private func isCurrentManagedPlayer(_ player: AVPlayer, kind: ManagedAVPlayerKind) -> Bool {
        switch kind {
        case .radio:
            radioPlayer === player
        case .stream:
            streamPlayer === player
        }
    }

    private func playbackRequested(for kind: ManagedAVPlayerKind) -> Bool {
        switch kind {
        case .radio:
            radioPlaybackRequested
        case .stream:
            streamPlaybackRequested
        }
    }

    @discardableResult
    func reconcileAirPlayRoute(resuming: Bool = false, outputs: [AVAudioSession.Port] = AirPlaySongRouting.outputs) -> Bool {
        guard phoneAudioAllowed, !isRadioMode, !isRemotePlaybackCaching,
              let url = currentPlaybackURL, url.isFileURL else { return false }
        let leavingAirPlay = !outputs.contains(.airPlay)
        let useAirPlay = AirPlaySongRouting.shouldRouteSong(
            outputs: outputs, url: url, processingActive: anyAIEffectActive || eqEnabled
        )
        guard useAirPlay != usesAirPlaySongPlayer || airPlayHandoffs.isPending else { return false }
        let position = activePlaybackTime()
        let autoplay = resuming || isPlaybackRequested
        let songID = currentSong?.id
        if let samples = airPlaySamples { airPlayHandoffs.retiringSamples = samples }
        stopStreamPlayer()
        cancelPendingTransitionWork()
        loadedEngine?.stop()
        lastKnownPlaybackTime = position
        clearPreferredStreamResumeTime()
        guard autoplay else {
            if let retiring = airPlayHandoffs.retiringSamples {
                retiring.stop { [weak self, weak retiring] in
                    Task { @MainActor in
                        guard let self, let retiring, self.airPlayHandoffs.retiringSamples === retiring,
                              !self.airPlayHandoffs.isPending else { return }
                        self.airPlayHandoffs.retiringSamples = nil
                    }
                }
            }
            return true
        }
        let request = airPlayHandoffs.begin()
        let restart: @MainActor () -> Void = { [weak self] in
            guard let self, self.airPlayHandoffs.isCurrent(request), self.currentSong?.id == songID,
                  self.currentPlaybackURL == url else { return }
            self.airPlayHandoffs.invalidate()
            // A seek can update the saved position while the renderer drains.
            self.startPlayingFile(url, startAt: self.lastKnownPlaybackTime, resetSeparation: false) { [weak self] in
                guard let self, self.anyAIEffectActive else { return }
                self.applyMLSeparationIfNeeded()
            }
        }
        if let retiring = airPlayHandoffs.retiringSamples {
            retiring.stop { [weak self] in
                Task { @MainActor in
                    guard let self, self.airPlayHandoffs.isCurrent(request) else { return }
                    if leavingAirPlay {
                        guard await self.airPlayHandoffs.waitForOutputDrain(request) else { return }
                    }
                    self.airPlayHandoffs.retiringSamples = nil
                    if self.audioSessionController.performWhenReady(restart, replacingPending: true) { restart() }
                }
            }
        } else if audioSessionController.performWhenReady(restart, replacingPending: true) { restart() }
        return true
    }
}
