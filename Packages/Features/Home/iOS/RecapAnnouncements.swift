import Foundation

/// Where the app points to the two recaps. One card on Home, one dot on the
/// avatar: they announce the listener's own recap and the website's together.
@MainActor
struct RecapAnnouncements {
    static let shared = RecapAnnouncements(
        personal: .shared,
        site: .forApp(
            isActive: FeatureSwitches.isRecapActive && !AppRuntime.isUITestMode,
            defaults: AppRuntime.isUITestMode ? nil : .standard
        )
    )

    let personal: RecapStore
    let site: RecapSiteStore

    /// The card belongs to the listener's own recap when there is one, and is
    /// remembered with the account; otherwise to the website's, and is
    /// remembered on the device.
    var showsHomeCard: Bool {
        if personal.recap != nil { return personal.showsHomeCard }
        // Not before it is known whether the card gets the listener's recap.
        return personal.hasAnswer && site.showsHomeCard
    }

    /// The year the card names.
    var year: Int? { personal.recap?.year ?? site.recap?.year }

    var showsAccountDot: Bool { personal.showsAccountDot || site.showsAccountDot }

    func load() async {
        async let own: Void = personal.loadIfNeeded()
        async let everyone: Void = site.loadIfNeeded()
        _ = await (own, everyone)
    }

    /// For good: signing out afterwards doesn't bring it back.
    func dismissHomeCard() {
        personal.dismissHomeCard()
        site.dismissHomeCard()
    }

    func accountOpened() {
        personal.accountOpened()
        site.accountOpened()
    }

    func watched(_ kind: RecapKind) {
        switch kind {
        case .personal:
            personal.markWatched()
            // The card said both are there; it isn't needed again after this.
            site.dismissHomeCard()
        case .site:
            if personal.showsHomeCard { site.markWatchedKeepingCard() } else { site.markWatched() }
        }
    }
}
