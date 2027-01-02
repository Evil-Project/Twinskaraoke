import Foundation
import Observation

/// Everything that can be heard in the site recap: the music, the soundbites
/// and the quote videos. The sound button turns off all of it.
@MainActor
@Observable
final class RecapSiteSound {
    let music: RecapMusicPlayer
    let quotes: RecapQuotePlayer
    @ObservationIgnored private let soundbites: RecapSoundbitePlayer
    @ObservationIgnored private var slide: RecapSiteSlide?
    @ObservationIgnored private let notificationCenter: NotificationCenter
    @ObservationIgnored private var appAudioObserver: NSObjectProtocol?
    /// The listener's own music started: nobody talks over it until the sound
    /// is turned off and on again. Readable for tests.
    @ObservationIgnored private(set) var gaveWay = false

    init(recap: KaraokeSiteRecap, firstSong: Int, notificationCenter: NotificationCenter = .default) {
        self.notificationCenter = notificationCenter
        music = RecapMusicPlayer(
            tracks: RecapSiteStory.songs, startIndex: firstSong,
            level: RecapSiteStory.musicLevel(during: nil), notificationCenter: notificationCenter
        )
        quotes = RecapQuotePlayer(quotes: recap.quotes)
        soundbites = RecapSoundbitePlayer(soundbites: recap.soundbites)
        appAudioObserver = notificationCenter.addObserver(
            forName: MediaPlaybackCoordinator.audioWillPlay, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.giveWay() }
        }
    }

    isolated deinit {
        if let appAudioObserver { notificationCenter.removeObserver(appAudioObserver) }
    }

    var isMuted: Bool { music.isMuted }

    func start() {
        music.start()
        soundbites.load()
    }

    /// Called for every slide that opens.
    func show(_ slide: RecapSiteSlide) {
        self.slide = slide
        soundbites.hush()
        quotes.stop()
        music.fade(to: RecapSiteStory.musicLevel(during: slide))
        if slide == .quotes { quotes.start() }
    }

    func say(_ line: Int) {
        guard slide == .soundbites, !isMuted, !gaveWay else { return }
        soundbites.say(line)
    }

    /// Pausing the story holds the voices and videos, never the music.
    func setPaused(_ paused: Bool) {
        soundbites.setPaused(paused)
        quotes.setPaused(paused)
    }

    func toggleMuted() {
        music.toggleMuted()
        gaveWay = false
        quotes.setMuted(isMuted)
        if isMuted { soundbites.hush() }
    }

    private func giveWay() {
        gaveWay = true
        soundbites.hush()
        quotes.setMuted(true)
    }

    func stop() {
        music.stop()
        quotes.stop()
        soundbites.close()
    }
}
