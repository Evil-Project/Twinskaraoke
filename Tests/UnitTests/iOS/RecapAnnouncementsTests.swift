import Foundation
import os
import Testing
@testable import Twinskaraoke

/// Who is told about which recap, and for how long.
@MainActor
@Suite("Recap announcements")
struct RecapAnnouncementsTests {
    private func makeDefaults() throws -> UserDefaults {
        let name = "RecapAnnouncementsTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    private func announcements(
        account: HomeAccount = .signedIn("one"), hasOwn: Bool = true, hasSite: Bool = true, defaults: UserDefaults
    ) throws -> RecapAnnouncements {
        let own = try hasOwn ? RecapFixtures.recap() : nil
        let site = try hasSite ? RecapSiteFixtures.recap() : nil
        return RecapAnnouncements(
            personal: RecapStore(service: .init(account: { account }, recap: { own }), defaults: defaults),
            site: RecapSiteStore(defaults: defaults, fetch: { site })
        )
    }

    @Test("Everyone gets the card: with both recaps, or with the site's alone")
    func whoSeesWhat() async throws {
        let both = try announcements(defaults: makeDefaults())
        #expect(!both.showsHomeCard && !both.showsAccountDot, "Nothing before anything has loaded")
        await both.load()
        #expect(both.showsHomeCard && both.showsAccountDot && both.personal.recap != nil && both.site.recap != nil)

        for (account, hasOwn) in [(HomeAccount.signedOut, true), (.signedIn("one"), false)] {
            let siteOnly = try announcements(account: account, hasOwn: hasOwn, defaults: makeDefaults())
            await siteOnly.load()
            #expect(siteOnly.personal.recap == nil && siteOnly.showsHomeCard && siteOnly.showsAccountDot && siteOnly.year == 2026)
        }

        let nothing = try announcements(account: .signedOut, hasSite: false, defaults: makeDefaults())
        await nothing.load()
        #expect(!nothing.showsHomeCard && !nothing.showsAccountDot && nothing.year == nil)
    }

    @Test("The site's card waits until it is known whether there is an own recap")
    func waits() async throws {
        let all = try announcements(defaults: makeDefaults())
        await all.site.loadIfNeeded()
        #expect(!all.showsHomeCard)
        await all.personal.loadIfNeeded()
        #expect(all.showsHomeCard)
    }

    @Test("Closing the card is for good, also signed out and after a relaunch")
    func dismissed() async throws {
        let defaults = try makeDefaults()
        let first = try announcements(defaults: defaults)
        await first.load()
        first.dismissHomeCard()
        #expect(!first.showsHomeCard && first.personal.isNew && first.site.isNew)
        for account in [HomeAccount.signedIn("one"), .signedOut] {
            let relaunched = try announcements(account: account, defaults: defaults)
            await relaunched.load()
            #expect(!relaunched.showsHomeCard)
        }
    }

    @Test("Watching the site's recap leaves the card for the listener's own")
    func watching() async throws {
        let defaults = try makeDefaults()
        let all = try announcements(defaults: defaults)
        await all.load()
        all.watched(.site)
        #expect(all.showsHomeCard && !all.site.isNew && all.personal.isNew)
        all.watched(.personal)
        #expect(!all.showsHomeCard && !all.showsAccountDot && !all.personal.isNew)
        let signedOut = try announcements(account: .signedOut, defaults: defaults)
        await signedOut.load()
        #expect(!signedOut.showsHomeCard)
    }

    @Test("Opening Account ends the dot for both")
    func dot() async throws {
        let all = try announcements(defaults: makeDefaults())
        await all.load()
        all.accountOpened()
        #expect(!all.showsAccountDot && all.showsHomeCard)
    }

    @Test("Switched off, the site's recap never shows")
    func switchedOff() async throws {
        let store = try RecapSiteStore.forApp(isActive: false, defaults: makeDefaults())
        await store.loadIfNeeded()
        #expect(store.recap == nil && !store.showsHomeCard && !store.showsAccountDot)
    }

    @Test("The site's recap is asked for hourly at most, and a failure keeps the one that is there")
    func refreshing() async throws {
        let recap = try RecapSiteFixtures.recap()
        let state = OSAllocatedUnfairLock(initialState: (requests: 0, fails: true))
        let store = try RecapSiteStore(defaults: makeDefaults(), fetch: {
            try state.withLock { state in
                state.requests += 1
                if state.fails { throw URLError(.notConnectedToInternet) }
                return recap
            }
        })
        let now = Date.now
        await store.loadIfNeeded(at: now)
        #expect(store.recap == nil && !store.showsHomeCard)
        state.withLock { $0.fails = false }
        await store.loadIfNeeded(at: now + 1)
        await store.loadIfNeeded(at: now + 60)
        #expect(store.recap == recap && state.withLock { $0.requests } == 2)
        state.withLock { $0.fails = true }
        await store.loadIfNeeded(at: now + 3700)
        #expect(store.recap == recap && state.withLock { $0.requests } == 3)
    }
}
