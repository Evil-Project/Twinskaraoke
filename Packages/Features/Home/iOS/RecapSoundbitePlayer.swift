import AVFoundation
import Foundation

/// Plays the recap's soundbites over each other, all about as loud.
@MainActor
final class RecapSoundbitePlayer {
    private let soundbites: [KaraokeSiteRecap.Soundbite]
    private let folder = URL.cachesDirectory.appending(path: "RecapSoundbites-\(UUID().uuidString)")
    private var clips: [Int: URL] = [:]
    private var playing: [AVAudioPlayer] = []
    private var loading: Task<Void, Never>?

    init(soundbites: [KaraokeSiteRecap.Soundbite]) { self.soundbites = soundbites }

    isolated deinit {
        loading?.cancel()
        try? FileManager.default.removeItem(at: folder)
    }

    /// Loads every clip, a few at a time. Called when the listener taps Play.
    func load() {
        guard loading == nil else { return }
        let folder = folder
        let jobs = soundbites.enumerated().compactMap { line, soundbite in
            soundbite.playbackURL.map { (line: line, url: $0, seconds: soundbite.seconds) }
        }
        loading = Task { [weak self] in
            await withTaskGroup(of: (Int, URL?).self) { group in
                var waiting = jobs.makeIterator()
                func addNext() {
                    guard let job = waiting.next() else { return }
                    group.addTask { await (job.line, RecapSoundbiteClip.prepare(job.url, seconds: job.seconds, in: folder)) }
                }
                for _ in 0 ..< 6 { addNext() }
                for await (line, clip) in group {
                    guard !Task.isCancelled else { return }
                    if let clip { self?.clips[line] = clip }
                    addNext()
                }
            }
        }
    }

    /// Says a line, if it has loaded by now.
    func say(_ line: Int) {
        playing.removeAll { !$0.isPlaying }
        guard let clip = clips[line], let player = try? AVAudioPlayer(contentsOf: clip) else { return }
        player.play()
        playing.append(player)
    }

    func setPaused(_ paused: Bool) {
        for player in playing { if paused { player.pause() } else { player.play() } }
    }

    func hush() {
        playing.forEach { $0.stop() }
        playing = []
    }

    /// Stops loading and deletes the clips.
    func close() {
        hush()
        loading?.cancel()
        clips = [:]
    }
}
