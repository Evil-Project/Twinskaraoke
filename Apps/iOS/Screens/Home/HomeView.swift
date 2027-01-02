import SwiftUI

struct HomeView: View {
    @Environment(HomeViewModel.self) var viewModel
    private let recentlyPlayed = RecentlyPlayedStore.shared
    private let recaps = RecapAnnouncements.shared
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.appReduceMotion) private var reduceMotion
    @State private var artworkPrefetchTracker = ArtworkPrefetchTracker()
    @State private var watchedRecap: RecapKind?

    private var loadingAnimation: Animation? {
        reduceMotion ? nil : AppMotion.standard
    }

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                ScrollView {
                    Group {
                        if viewModel.isLoading {
                            // Top Picks, then Recently Played when it has
                            // entries: the shelves that hold playlists.
                            HomeSkeletonView(
                                availableWidth: proxy.size.width,
                                playlistShelfCount: recentlyPlayed.playlists.isEmpty ? 1 : 2
                            )
                            .transition(.opacity)
                        } else if viewModel.homeIsEmpty {
                            VStack(alignment: .leading, spacing: AM.Spacing.xxl) {
                                HomeLoadFailedView {
                                    viewModel.fetchHomeData(force: true)
                                }
                                .frame(minHeight: recentlyPlayed.playlists.isEmpty ? proxy.size.height * 0.6 : nil)
                                // Played playlists are stored on the device, so
                                // they stay available alongside the error.
                                if !recentlyPlayed.playlists.isEmpty {
                                    PlaylistCarousel(
                                        title: String(localized: "Recently Played"),
                                        playlists: recentlyPlayed.playlists
                                    )
                                    .accessibilityIdentifier("Home.RecentlyPlayed")
                                }
                            }
                            .transition(.opacity)
                        } else {
                            VStack(alignment: .leading, spacing: AM.Spacing.l) {
                                if viewModel.isShowingSavedContent {
                                    HomeSavedContentNotice()
                                }
                                recapCard
                                homeOverview(availableWidth: proxy.size.width)
                            }
                            .transition(.opacity)
                        }
                    }
                    .animation(loadingAnimation, value: viewModel.isLoading)
                    .animation(loadingAnimation, value: recaps.showsHomeCard)
                    .animation(loadingAnimation, value: recaps.site.recap == nil)
                    .padding(.top, AM.Spacing.l)
                    .padding(.bottom, AM.Spacing.l)
                }
                .smoothScrolling()
                .scrollEdgeHaptic()
                .musicScreenBackground()
            }
            .navigationTitle("Home")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    AccountToolbarButton()
                }
            }
            .refreshableWithTick {
                await viewModel.refreshHomeData()
                await recaps.load()
            }
            .task { viewModel.fetchHomeData() }
            .recapPlayer($watchedRecap)
            .onChange(of: artworkPrefetchSignature) { _, _ in
                prefetchVisibleArtworkIfNeeded()
            }
            .onAppear {
                prefetchVisibleArtworkIfNeeded()
            }
            .onDisappear {
                artworkPrefetchTracker.reset()
                ArtworkPrefetcher.shared.cancel(reason: "home songs")
                ArtworkPrefetcher.shared.cancel(reason: "home playlists")
            }
        }
    }

    @ViewBuilder private var recapCard: some View {
        if recaps.showsHomeCard, let year = recaps.year {
            RecapHomeCard(
                year: year,
                watchPersonal: recaps.personal.recap == nil ? nil : { watch(.personal) },
                watchSite: recaps.site.recap == nil ? nil : { watch(.site) },
                dismiss: dismissRecap
            )
            .padding(.bottom, AM.Spacing.m)
            .transition(.opacity)
        }
    }

    private func watch(_ recap: RecapKind) {
        AppHaptic.commit.play()
        watchedRecap = recap
    }

    private func dismissRecap() {
        AppHaptic.dismiss.play()
        recaps.dismissHomeCard()
    }

    @ViewBuilder
    private func homeOverview(availableWidth: CGFloat) -> some View {
        if AM.Layout.usesWideCanvas(
            horizontalSizeClass: horizontalSizeClass,
            availableWidth: availableWidth
        ) {
            wideHomeOverview
        } else {
            compactHomeOverview
        }
    }

    private var compactHomeOverview: some View {
        VStack(alignment: .leading, spacing: AM.Spacing.xxl) {
            topPicksShelf()
                .shelfEntrance(index: 0)

            if !recentlyPlayed.playlists.isEmpty {
                PlaylistCarousel(title: String(localized: "Recently Played"), playlists: recentlyPlayed.playlists)
                    .accessibilityIdentifier("Home.RecentlyPlayed")
                    .shelfEntrance(index: 1)
            }

            if !viewModel.suggestions.isEmpty {
                HomeSongSection(title: String(localized: "Made for You"), songs: viewModel.suggestions)
                    .shelfEntrance(index: 2)
            }

            // Named and placed as on the website's Home: the 7-day trending
            // list, right below Made for You.
            if !viewModel.trending.isEmpty {
                HomeSongSection(title: String(localized: "Trending This Week"), songs: viewModel.trending)
                    .shelfEntrance(index: 3)
            }

            latestSingleSection()
                .shelfEntrance(index: 4)

            if !viewModel.newReleases.isEmpty {
                HomeSongSection(title: String(localized: "New Releases"), songs: viewModel.newReleases)
                    .shelfEntrance(index: 5)
            }
        }
    }

    private var wideHomeOverview: some View {
        VStack(alignment: .leading, spacing: AM.Spacing.xxl) {
            WideHomeHero(
                song: homeHeroSong,
                context: homeHeroContext,
                latestRelease: viewModel.heroLatestRelease,
                playlist: viewModel.recentPlaylists.first,
                shuffleMix: viewModel.heroShuffleMix
            )
            .shelfEntrance(index: 0)

            HStack(alignment: .top, spacing: AM.Spacing.xxl) {
                VStack(alignment: .leading, spacing: AM.Spacing.xxl) {
                    topPicksShelf(horizontalPadding: 0)

                    if !recentlyPlayed.playlists.isEmpty {
                        PlaylistCarousel(
                            title: String(localized: "Recently Played"),
                            playlists: recentlyPlayed.playlists,
                            horizontalPadding: 0
                        )
                        .accessibilityIdentifier("Home.RecentlyPlayed")
                    }

                    if !viewModel.suggestions.isEmpty {
                        HomeSongSection(title: String(localized: "Made for You"), songs: viewModel.suggestions, horizontalPadding: 0)
                    }
                }
                .frame(minWidth: 520, maxWidth: .infinity, alignment: .topLeading)
                .layoutPriority(1)
                .shelfEntrance(index: 1)

                VStack(alignment: .leading, spacing: AM.Spacing.xxl) {
                    latestSingleSection(horizontalPadding: 0)

                    if !viewModel.newReleases.isEmpty {
                        WideSongListPanel(title: String(localized: "New Releases"), songs: Array(viewModel.newReleases.prefix(6)))
                    }

                    if !viewModel.trending.isEmpty {
                        WideSongListPanel(title: String(localized: "Trending This Week"), songs: Array(viewModel.trending.prefix(6)))
                    }
                }
                .frame(
                    width: AM.Layout.wideInspectorWidth,
                    alignment: .topLeading
                )
                .shelfEntrance(index: 2)
            }
        }
        .frame(maxWidth: AM.Layout.wideContentMaxWidth, alignment: .topLeading)
        .frame(maxWidth: .infinity, alignment: .top)
        .padding(.horizontal, AM.Spacing.screenMargin)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("Home.WideOverview")
    }

    private var homeHeroSong: Song? {
        viewModel.latestSingle ?? viewModel.suggestions.first ?? viewModel.newReleases.first ?? viewModel.trending.first
    }

    private var homeHeroContext: [Song] {
        if !viewModel.latestSingleContext.isEmpty { return viewModel.latestSingleContext }
        if !viewModel.suggestions.isEmpty { return viewModel.suggestions }
        if !viewModel.newReleases.isEmpty { return viewModel.newReleases }
        return viewModel.trending
    }

    private var artworkPrefetchSongs: [Song] {
        [homeHeroSong].compactMap { $0 }
            + Array(viewModel.suggestions.prefix(8))
            + Array(viewModel.newReleases.prefix(8))
            + Array(viewModel.trending.prefix(8))
    }

    private var artworkPrefetchPlaylists: [Playlist] {
        Array((recentlyPlayed.playlists + viewModel.recentPlaylists).prefix(8))
    }

    private var artworkPrefetchSignature: ArtworkPrefetchSignature {
        ArtworkPrefetchSignature(
            songs: artworkPrefetchSongs,
            playlists: artworkPrefetchPlaylists
        )
    }

    private func prefetchVisibleArtworkIfNeeded() {
        artworkPrefetchTracker.prefetch(
            signature: artworkPrefetchSignature,
            songs: artworkPrefetchSongs,
            playlists: artworkPrefetchPlaylists,
            songReason: "home songs",
            playlistReason: "home playlists",
            songLimit: 18,
            playlistLimit: 12
        )
    }

    @ViewBuilder
    private func topPicksShelf(horizontalPadding: CGFloat = AM.Spacing.screenMargin) -> some View {
        if !viewModel.recentPlaylists.isEmpty {
            PlaylistCarousel(
                title: String(localized: "Top Picks for You"),
                playlists: viewModel.recentPlaylists,
                isLoadingMore: viewModel.isLoadingMoreTopPicks,
                onAppearItem: { viewModel.loadMoreTopPicksIfNeeded(current: $0) },
                apiURL: { startIndex, pageSize in
                    viewModel.topPicksURLForList(startIndex: startIndex, pageSize: pageSize)
                },
                horizontalPadding: horizontalPadding
            )
        }
    }

    @ViewBuilder
    private func latestSingleSection(horizontalPadding: CGFloat = AM.Spacing.screenMargin) -> some View {
        if let latestSingle = viewModel.latestSingle {
            LatestSingleSection(
                song: latestSingle,
                context: viewModel.latestSingleContext.isEmpty ? [latestSingle] : viewModel.latestSingleContext,
                horizontalPadding: horizontalPadding
            )
        }
    }
}

/// Shown when nothing on Home could be loaded, which almost always means no
/// connection. Downloads still play, so it says where to find them. New shares
/// Home's data, so it shows the same state.
struct HomeLoadFailedView: View {
    var title = String(localized: "Couldn't load Home")
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: AM.Spacing.l) {
            MusicEmptyState(
                title: title,
                message: String(localized: "Check your connection and try again. Your downloads are in Library.")
            )
            MusicEmptyActionButton(title: String(localized: "Try Again")) {
                AppHaptic.selection.play()
                onRetry()
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("HomeLoadFailed")
    }
}

#Preview("Home Load Failed") {
    HomeLoadFailedView(onRetry: {})
        .musicScreenBackground()
}
