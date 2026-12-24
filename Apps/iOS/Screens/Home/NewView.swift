import SwiftUI

struct NewView: View {
    @Environment(HomeViewModel.self) var viewModel
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.appReduceMotion) private var reduceMotion
    @State private var artworkPrefetchTracker = ArtworkPrefetchTracker()

    private var loadingAnimation: Animation? {
        reduceMotion ? nil : AppMotion.standard
    }

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                ScrollView {
                    Group {
                        if viewModel.isLoading {
                            NewSkeletonView(availableWidth: proxy.size.width)
                                .transition(.opacity)
                        } else if viewModel.newIsEmpty {
                            // Bandle loads on its own, so it stays reachable
                            // when the New feeds fail.
                            VStack(spacing: AM.Spacing.xxl) {
                                BandleEntryCard()
                                HomeLoadFailedView(title: String(localized: "Couldn't load New")) {
                                    viewModel.fetchHomeData(force: true)
                                }
                                .frame(minHeight: proxy.size.height * 0.6)
                            }
                            .transition(.opacity)
                        } else {
                            VStack(alignment: .leading, spacing: AM.Spacing.l) {
                                if viewModel.isShowingSavedContent {
                                    HomeSavedContentNotice(refresh: viewModel.refreshHomeData)
                                }
                                newOverview(availableWidth: proxy.size.width)
                            }
                            .transition(.opacity)
                        }
                    }
                    .animation(loadingAnimation, value: viewModel.isLoading)
                    .padding(.top, AM.Spacing.l)
                    .padding(.bottom, AM.Spacing.l)
                }
                .smoothScrolling()
                .scrollEdgeHaptic()
                .musicScreenBackground()
            }
            .navigationTitle("New")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    AccountToolbarButton()
                }
            }
            .refreshableWithTick { await viewModel.refreshHomeData() }
            .task { viewModel.fetchHomeData() }
            .onChange(of: artworkPrefetchSignature) { _, _ in
                prefetchVisibleArtworkIfNeeded()
            }
            .onAppear {
                prefetchVisibleArtworkIfNeeded()
            }
            .onDisappear {
                artworkPrefetchTracker.reset()
                ArtworkPrefetcher.shared.cancel(reason: "new songs")
                ArtworkPrefetcher.shared.cancel(reason: "new playlists")
            }
        }
    }

    @ViewBuilder
    private func newOverview(availableWidth: CGFloat) -> some View {
        if AM.Layout.usesWideCanvas(
            horizontalSizeClass: horizontalSizeClass,
            availableWidth: availableWidth
        ) {
            wideNewOverview
        } else {
            compactNewOverview
        }
    }

    private var compactNewOverview: some View {
        VStack(alignment: .leading, spacing: AM.Spacing.xxl) {
            BandleEntryCard()
                .shelfEntrance(index: 0)

            if viewModel.playableLatestSetlist != nil || !viewModel.trending.isEmpty {
                NewFeaturedRail(latestStream: viewModel.playableLatestSetlist, trending: viewModel.trending)
                    .shelfEntrance(index: 1)
            }

            if !viewModel.newReleases.isEmpty {
                NewSongRail(title: String(localized: "Up Next"), songs: Array(viewModel.newReleases.prefix(8)))
                    .shelfEntrance(index: 2)
            }

            // The website's "Trending This Week": the 7-day trending list. See
            // All opens all of it, so it isn't repeated as a rail below.
            if !viewModel.trending.isEmpty {
                NewSongListPreview(title: String(localized: "Trending This Week"), songs: viewModel.trending)
                    .shelfEntrance(index: 3)
            }

            if !viewModel.recentPlaylists.isEmpty {
                NewPlaylistRail(title: String(localized: "New This Week"), playlists: viewModel.recentPlaylists)
                    .shelfEntrance(index: 4)
            }

            if !viewModel.newReleases.isEmpty {
                NewSongRail(title: String(localized: "New Releases"), songs: viewModel.newReleases)
                    .shelfEntrance(index: 5)
            }
        }
    }

    private var wideNewOverview: some View {
        VStack(alignment: .leading, spacing: AM.Spacing.xxl) {
            WideNewHero(
                primary: viewModel.newReleases.first,
                trending: viewModel.trending,
                context: viewModel.newReleases.isEmpty ? viewModel.trending : viewModel.newReleases,
                playlist: viewModel.recentPlaylists.first
            )

            BandleEntryCard()

            if viewModel.playableLatestSetlist != nil || !viewModel.trending.isEmpty {
                NewFeaturedRail(latestStream: viewModel.playableLatestSetlist, trending: viewModel.trending)
            }

            HStack(alignment: .top, spacing: AM.Spacing.xxl) {
                VStack(alignment: .leading, spacing: AM.Spacing.xxl) {
                    if !viewModel.newReleases.isEmpty {
                        NewSongRail(title: String(localized: "Up Next"), songs: Array(viewModel.newReleases.prefix(8)))
                    }

                    if !viewModel.recentPlaylists.isEmpty {
                        NewPlaylistRail(title: String(localized: "New This Week"), playlists: viewModel.recentPlaylists)
                    }

                    if !viewModel.newReleases.isEmpty {
                        NewSongRail(title: String(localized: "New Releases"), songs: viewModel.newReleases)
                    }
                }
                .frame(minWidth: 520, maxWidth: .infinity, alignment: .topLeading)
                .layoutPriority(1)

                VStack(alignment: .leading, spacing: AM.Spacing.xxl) {
                    if !viewModel.trending.isEmpty {
                        NewSongListPreview(
                            title: String(localized: "Trending This Week"),
                            songs: viewModel.trending,
                            horizontalPadding: 0
                        )
                    }
                }
                .frame(width: AM.Layout.wideInspectorWidth, alignment: .topLeading)
            }
        }
        .frame(maxWidth: AM.Layout.wideContentMaxWidth, alignment: .topLeading)
        .frame(maxWidth: .infinity, alignment: .top)
        .padding(.horizontal, AM.Spacing.screenMargin)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("New.WideOverview")
    }

    private var artworkPrefetchSongs: [Song] {
        [viewModel.newReleases.first, viewModel.trending.first].compactMap { $0 }
            + Array(viewModel.newReleases.prefix(12))
            + Array(viewModel.trending.prefix(8))
    }

    private var artworkPrefetchPlaylists: [Playlist] {
        Array(viewModel.recentPlaylists.prefix(8))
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
            songReason: "new songs",
            playlistReason: "new playlists",
            songLimit: 18,
            playlistLimit: 12
        )
    }
}
