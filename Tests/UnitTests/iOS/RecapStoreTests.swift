import Foundation
import os
import Testing
@testable import Twinskaraoke

@MainActor
@Suite("Recap store")
struct RecapStoreTests {
    /// What the fake server and session answer.
    private nonisolated final class Backend: Sendable {
        struct State {
            var account: HomeAccount? = .signedIn("one")
            var result: Result<KaraokeRecap?, URLError> = .success(nil)
            var requests = 0
            /// Signs in someone else while a request runs.
            var switchesAccountTo: HomeAccount?
        }
        let state = OSAllocatedUnfairLock(initialState: State())

        var service: RecapStore.Service {
            RecapStore.Service(account: { self.state.withLock { $0.account } }, recap: {
                try self.state.withLock { state in
                    state.requests += 1
                    if let next = state.switchesAccountTo { state.account = next }
                    return try state.result.get()
                }
            })
        }
    }

    private func makeDefaults() throws -> UserDefaults {
        let name = "RecapStoreTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    private func backend(year: Int = 2026) throws -> Backend {
        let backend = Backend()
        let recap = try RecapFixtures.recap(year: year)
        backend.state.withLock { $0.result = .success(recap) }
        return backend
    }

    @Test("A new recap shows the card, the dot and New")
    func announces() async throws {
        let store = try RecapStore(service: backend().service, defaults: makeDefaults())
        await store.loadIfNeeded()
        #expect(store.showsHomeCard && store.showsAccountDot && store.isNew)
    }

    @Test("Nothing shows signed out, without a recap or offline")
    func staysQuiet() async throws {
        let signedOut = try backend()
        signedOut.state.withLock { $0.account = .signedOut }
        let none = Backend()
        let offline = Backend()
        offline.state.withLock { $0.result = .failure(URLError(.notConnectedToInternet)) }
        for backend in [signedOut, none, offline] {
            let store = try RecapStore(service: backend.service, defaults: makeDefaults())
            await store.loadIfNeeded()
            #expect(store.recap == nil && !store.showsHomeCard && !store.showsAccountDot && !store.isNew)
        }
        #expect(signedOut.state.withLock { $0.requests } == 0)
    }

    @Test("Switched off, the app never has a recap to show")
    func switchedOff() async throws {
        let service = RecapStore.Service.forApp(isActive: false)
        #expect(await service.account() == .signedOut)
        #expect(try await service.recap() == nil)
        let store = try RecapStore(service: service, defaults: makeDefaults())
        await store.loadIfNeeded()
        #expect(store.recap == nil && !store.showsHomeCard && !store.showsAccountDot && !store.isNew)
    }

    @Test("A failed load is tried again, a finished one isn't")
    func retries() async throws {
        let backend = Backend()
        backend.state.withLock { $0.result = .failure(URLError(.timedOut)) }
        let store = try RecapStore(service: backend.service, defaults: makeDefaults())
        await store.loadIfNeeded()
        let recap = try RecapFixtures.recap()
        backend.state.withLock { $0.result = .success(recap) }
        await store.loadIfNeeded()
        await store.loadIfNeeded()
        #expect(store.recap == recap)
        #expect(backend.state.withLock { $0.requests } == 2)
    }

    @Test("A recap released while the app is open shows on the way back, asked for hourly at most")
    func laterRelease() async throws {
        let backend = Backend()
        let store = try RecapStore(service: backend.service, defaults: makeDefaults())
        await store.returnedToApp(at: .now + 7200)
        #expect(backend.state.withLock { $0.requests } == 0, "Home asks first")
        await store.loadIfNeeded()
        await store.returnedToApp(at: .now + 60)
        #expect(backend.state.withLock { $0.requests } == 1)

        let later = Date.now + 3700
        await store.returnedToApp(at: later)
        await store.returnedToApp(at: later + 60)
        #expect(backend.state.withLock { $0.requests } == 2 && store.recap == nil)

        let recap = try RecapFixtures.recap()
        backend.state.withLock { $0.result = .success(recap) }
        await store.returnedToApp(at: later + 3600)
        #expect(store.showsHomeCard && store.showsAccountDot)
        await store.returnedToApp(at: later + 9000)
        #expect(backend.state.withLock { $0.requests } == 3, "A recap that is there isn't asked for again")
    }

    @Test("Each announcement ends on its own and stays ended after a relaunch")
    func remembers() async throws {
        let defaults = try makeDefaults()
        let store = try RecapStore(service: backend().service, defaults: defaults)
        await store.loadIfNeeded()
        store.dismissHomeCard()
        #expect(!store.showsHomeCard && store.showsAccountDot && store.isNew)
        store.accountOpened()
        #expect(!store.showsAccountDot && store.isNew)

        let relaunched = try RecapStore(service: backend().service, defaults: defaults)
        await relaunched.loadIfNeeded()
        #expect(!relaunched.showsHomeCard && !relaunched.showsAccountDot && relaunched.isNew)
        relaunched.markWatched()
        #expect(!relaunched.isNew && relaunched.recap != nil)
    }

    @Test("Watching ends every announcement, and next year's recap starts over")
    func nextYear() async throws {
        let defaults = try makeDefaults()
        let store = try RecapStore(service: backend().service, defaults: defaults)
        await store.loadIfNeeded()
        store.markWatched()
        #expect(!store.showsHomeCard && !store.showsAccountDot && !store.isNew)

        let next = try RecapStore(service: backend(year: 2027).service, defaults: defaults)
        await next.loadIfNeeded()
        #expect(next.showsHomeCard && next.showsAccountDot && next.isNew)
    }

    @Test("Everyone sees the recap again after the reset, also after watching the old one")
    func reset() async throws {
        let defaults = try makeDefaults()
        defaults.set(Data(#"{"one":{"cardYear":2026,"dotYear":2026,"watchedYear":2026}}"#.utf8), forKey: "nk.recap.v1")
        let store = try RecapStore(service: backend().service, defaults: defaults)
        await store.loadIfNeeded()
        #expect(store.showsHomeCard && store.showsAccountDot && store.isNew)
        #expect(defaults.object(forKey: "nk.recap.v1") == nil)
    }

    @Test("One account's dismissal doesn't answer for another")
    func perAccount() async throws {
        let backend = try backend()
        let store = try RecapStore(service: backend.service, defaults: makeDefaults())
        await store.loadIfNeeded()
        store.markWatched()
        backend.state.withLock { $0.account = .signedIn("two") }
        await store.accountMayHaveChanged()
        #expect(store.showsHomeCard && store.isNew)
        backend.state.withLock { $0.account = .signedOut }
        await store.accountMayHaveChanged()
        #expect(store.recap == nil)
        backend.state.withLock { $0.account = .signedIn("one") }
        await store.accountMayHaveChanged()
        #expect(store.recap != nil && !store.isNew)
    }

    @Test("A screen that goes away doesn't take the recap from the others")
    func callerCancelled() async throws {
        let recap = try RecapFixtures.recap()
        let started = AsyncStream<Void>.makeStream()
        let released = AsyncStream<Void>.makeStream()
        let service = RecapStore.Service(account: { .signedIn("one") }, recap: {
            started.continuation.yield()
            // Ends early when the request is cancelled.
            for await _ in released.stream { break }
            try Task.checkCancellation()
            return recap
        })
        let store = try RecapStore(service: service, defaults: makeDefaults())
        let home = Task { await store.loadIfNeeded() }
        for await _ in started.stream { break }
        home.cancel()
        released.continuation.yield()
        await home.value
        #expect(store.recap == recap)
    }

    @Test("A recap that arrives after the account changed is dropped")
    func lateAnswer() async throws {
        let backend = try backend()
        backend.state.withLock { $0.switchesAccountTo = .signedIn("two") }
        let store = try RecapStore(service: backend.service, defaults: makeDefaults())
        await store.loadIfNeeded()
        #expect(store.recap == nil)
    }
}
