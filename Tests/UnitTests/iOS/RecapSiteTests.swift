import Foundation
import os
import Testing
@testable import Twinskaraoke

@MainActor
@Suite("Site recap")
struct RecapSiteTests {
    @Test("The website's answer is read, also with parts missing")
    func decoding() throws {
        let recap = try RecapSiteFixtures.recap()
        #expect(recap.radio?.listenersByHour.count == 24 && recap.quotes.first?.submitter == nil)
        #expect(recap.soundbites.map(\.playbackURL?.absoluteString) == [
            "https://storage.neurokaraoke.com/soundbites/Evil/Real%20Voice.mp3", "https://storage.neurokaraoke.com/soundbites/a%20b.mp3",
        ])
        let bare = try RecapSiteFixtures.recap(radio: "null", topPlaylist: "null", lists: "[]")
        #expect(bare.radio == nil && bare.topPlaylist == nil && bare.playlistFavorite == nil)
    }

    @Test("Slides without anything to show are skipped")
    func slides() throws {
        let full = try RecapSiteStory(recap: RecapSiteFixtures.recap())
        #expect(full.slides == [
            .hours, .radio, .listeners, .countries, .onRepeat, .topFive, .traffic, .covers,
            .artworks, .soundbites, .channels, .quotes, .playlists, .apps, .end,
        ])
        let bare = try RecapSiteStory(recap: RecapSiteFixtures.recap(radio: "null", lists: "[]"))
        #expect(bare.slides == [.hours, .listeners, .countries, .onRepeat, .topFive, .traffic, .covers, .channels, .playlists, .apps, .end])
    }

    @Test("Slides stay as long as on the website")
    func durations() throws {
        let story = try RecapSiteStory(recap: RecapSiteFixtures.recap())
        #expect(story.duration(of: .hours) == 7 && story.duration(of: .radio) == 10 && story.duration(of: .apps) == 10)
        #expect(story.duration(of: .artworks) == 60 && story.duration(of: .channels) == 12)
        #expect(story.duration(of: .soundbites) == 6)
        #expect(abs(story.duration(of: .quotes) - 17.2) < 0.001)
    }

    @Test("Shares and podiums are worked out from the plays")
    func numbers() throws {
        let story = try RecapSiteStory(recap: RecapSiteFixtures.recap())
        #expect(story.share(of: story.plays(of: "Evil")) == 40 && story.guestShare == 10)
        #expect(story.podiumHeight(plays: 400) == 268 && story.podiumHeight(plays: 1) == 118)
        #expect(story.coverCount == 11 && RecapSiteStory.years(513_596) == 59)
    }

    @Test("Each theme starts with its own song")
    func firstSong() {
        #expect(RecapSiteStory.songs.count == 4)
        #expect(RecapSiteStory.firstSong(theme: "neuro") == 0 && RecapSiteStory.firstSong(theme: "dark") == 0)
        #expect(RecapSiteStory.firstSong(theme: "evil", pickSecond: false) == 1)
        #expect(RecapSiteStory.firstSong(theme: "evil", pickSecond: true) == 2)
        #expect(RecapSiteStory.firstSong(theme: "smocus") == 3)
        #expect(RecapMusicPlayer(tracks: RecapSiteStory.songs, startIndex: 3, notificationCenter: NotificationCenter(), pauseAppPlayback: {}).trackIndex == 3)
        #expect(RecapSiteStory.musicLevel(during: .soundbites) == 0.13 && RecapSiteStory.musicLevel(during: .quotes) == 0.05)
    }

    @Test("Nobody talks over the listener's own music until the sound is turned on again")
    func takeover() async throws {
        let center = NotificationCenter()
        let sound = try RecapSiteSound(recap: RecapSiteFixtures.recap(), firstSong: 0, notificationCenter: center)
        center.post(name: MediaPlaybackCoordinator.audioWillPlay, object: nil)
        let deadline = ContinuousClock.now + .seconds(5)
        while !sound.gaveWay, ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(10)) }
        #expect(sound.gaveWay)
        sound.toggleMuted()
        #expect(sound.isMuted && !sound.gaveWay)
    }

    @Test("The request goes to the global host without the session, and changes every hour")
    func request() throws {
        let date = try #require(ISO8601DateFormatter().date(from: "2027-01-02T03:59:00Z"))
        let request = try #require(KaraokeAPIClient.siteRecapRequest(now: date))
        #expect(request.url?.absoluteString == "https://storage.neurokaraoke.com/image/recap/site-2026.json?v=2027010203")
        #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
        #expect(KaraokeAPIClient.siteRecapRequest(now: date + 60)?.url != request.url)
    }

    @Test("Quotes decide for themselves when they are over")
    func quotesAreNotTimed() async throws {
        var waits = 0
        let story = try RecapSiteStory(recap: RecapSiteFixtures.recap())
        let model = RecapPlaybackModel(
            slides: story.slides,
            timing: { .init(duration: story.duration(of: $0), endsByItself: $0 != .quotes) },
            sleep: { _ in waits += 1 }
        )
        model.start()
        while model.slide != .quotes { model.next() }
        await model.waitForNextSlide()
        #expect(waits == 0 && model.slide == .quotes)
        model.next()
        await model.waitForNextSlide()
        #expect(waits == 1 && model.slide == .apps)
    }

    // MARK: - Artworks

    @Test("Every artwork comes to the front within its minute", arguments: [1, 30, 42, 50, 223])
    func artworks(count: Int) {
        var wall = RecapArtworkWall(artworkCount: count)
        var seen = Set<Int>()
        let steps = Int(60 / RecapArtworkWall.stepDuration)
        for _ in 0 ... steps {
            for ring in wall.cards.indices {
                seen.insert(wall.cards[ring][RecapArtworkWall.place(halfWay: false, ring: ring, step: wall.step)])
            }
            wall.advance()
        }
        #expect(seen.count == count)
        #expect(wall.cards.joined().allSatisfy { (0 ..< count).contains($0) })
    }

    @Test("A card only changes at the back, where it can't be seen")
    func hiddenChanges() {
        var wall = RecapArtworkWall(artworkCount: 223)
        for _ in 0 ..< 60 {
            let before = wall.cards
            wall.advance()
            let elapsed = Double(wall.step) * RecapArtworkWall.stepDuration
            for ring in before.indices {
                for card in before[ring].indices where before[ring][card] != wall.cards[ring][card] {
                    #expect(RecapArtworkWall.pose(ring: ring, card: card, elapsed: elapsed).opacity == 0)
                }
                let front = RecapArtworkWall.pose(ring: ring, card: RecapArtworkWall.place(halfWay: false, ring: ring, step: wall.step), elapsed: elapsed)
                #expect(abs(front.x) < 0.01 && front.opacity == 1 && front.scale > 1.19)
            }
        }
    }

    // MARK: - Soundbites

    @Test("Soundbites start one at a time, speed up, and all fit in the slide")
    func schedule() throws {
        let schedule = RecapSoundbiteSchedule(seconds: Array(repeating: 2, count: 70))
        let entries = schedule.entries
        #expect(entries.count == 70 && entries.map(\.line) == Array(0 ..< 70))
        let gaps = zip(entries.dropFirst(), entries).map { $0.start - $1.start }
        #expect(try abs(#require(gaps.first) - 0.95) < 0.001 && abs(#require(gaps.last) - 0.42) < 0.001)
        #expect(zip(gaps, gaps.dropFirst()).allSatisfy { $0 >= $1 - 0.0001 })
        #expect(try #require(entries.last).end < 5 + 0.5 * 70)
        for time in stride(from: 0.0, to: 40, by: 0.5) {
            let places = schedule.visible(at: time).map(\.place)
            #expect(Set(places).count == places.count && places.allSatisfy { (0 ..< 8).contains($0) })
        }
        #expect(RecapSoundbiteSchedule(seconds: [0.4]).entries.first?.end == 1.5, "A short one still shows long enough to read")
    }

    @Test("A clip starts at the voice and is brought to the same loudness")
    func loudness() {
        func cut(_ samples: [Float], seconds: Double = 1) -> RecapSoundbiteClip.Cut {
            samples.withUnsafeBufferPointer { RecapSoundbiteClip.cut($0, sampleRate: 10, seconds: seconds) }
        }
        let quiet = cut([0, 0.01] + Array(repeating: 0.1, count: 20))
        #expect(quiet.start == 2 && quiet.end == 12 && abs(quiet.gain - 1.5) < 0.001)
        #expect(abs(cut(Array(repeating: 0.1, count: 9) + [1]).gain - 0.45) < 0.02, "Never louder than its peak allows")
        #expect(cut([]).end == 0 && cut([0, 0]).gain.isFinite)
    }

    // MARK: - Quotes

    /// How many tenths of a second a quote stays.
    private func ticks(length: Double, position: (Int) -> Double, ended: Bool = false, failed: Bool = false) -> Int {
        var progress = RecapQuoteProgress(length: length)
        for tick in 1 ..< 1000 where progress.advance(by: 0.1, position: position(tick), hasEnded: ended, hasFailed: failed) == .next { return tick }
        return 1000
    }

    @Test("A quote goes on after it was said, and never hangs on a video")
    func quotes() {
        #expect((57 ... 59).contains(ticks(length: 5) { Double($0) / 10 }))
        #expect(ticks(length: 5, position: { _ in 3 }, ended: true) == 8)
        #expect((50 ... 51).contains(ticks(length: 5, position: { _ in 0 }, failed: true)))
        #expect((100 ... 101).contains(ticks(length: 5) { _ in 0 }))
    }
}
