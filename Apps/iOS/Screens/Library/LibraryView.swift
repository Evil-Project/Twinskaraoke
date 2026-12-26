import Foundation
import SwiftUI

struct PlaylistSongCountLabel: View {
    let playlist: Playlist
    var fallbackText: String?
    var prefersDetailCount = true

    private let countStore = PlaylistSongCountStore.shared

    private var labelText: String? {
        if let count = countStore.displayedCount(
            for: playlist,
            prefersDetailCount: prefersDetailCount
        ) {
            return SongCountText.songs(count)
        }
        return fallbackText
    }

    var body: some View {
        ZStack(alignment: .leading) {
            Color.clear
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
            if let labelText {
                Text(labelText)
            }
        }
        .task(id: playlist.id) {
            countStore.loadIfNeeded(
                for: playlist,
                forceDetailCount: prefersDetailCount
                    && PlaylistSongCountStore.needsDetailCount(
                        for: playlist,
                        isSaved: SavedPlaylistsStore.shared.isSaved(playlist)
                    )
            )
        }
    }
}

struct LibraryView: View {
    /// Owned here, on the view that owns the NavigationStack, and passed down.
    ///
    /// Apple's guidance for the zoom transition is that the namespace belongs to
    /// the stack root rather than to a pushed screen — see the discussion under
    /// developer.apple.com/forums/thread/810944. It previously lived on
    /// PlaylistsGridScreen, one level below the stack.
    @Namespace private var zoomNamespace
    @State var viewModel = PlaylistsViewModel()
    @State private var recentSongsViewModel = LibrarySongsViewModel()
    private let savedStore = SavedPlaylistsStore.shared
    private let favorites = FavoritesManager.shared
    private let pinStore = PinnedPlaylistsStore.shared
    private let categoriesStore = LibraryCategoriesStore.shared
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.appReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var showCreateSheet = false
    @State private var isEditingCategories = false
    @State private var path = NavigationPath()
    @State private var favoritesRefreshTask: Task<Void, Never>?
    @AppStorage(AppLanguage.storageKey) private var languageMode: String = AppLanguage.system.rawValue

    private var usesCompactToolbar: Bool {
        horizontalSizeClass == .compact
    }

    var body: some View {
        let recentlyAddedSongs = Array(recentSongsViewModel.songs.prefix(12))
        let pinned = pinnedPlaylists
        NavigationStack(path: $path) {
            GeometryReader { proxy in
                if isEditingCategories {
                    // Replaces the whole overview, as Apple Music's Library
                    // edit does: pins and Recently Added can't be edited here.
                    LibraryCategoryEditor(onDone: endEditingCategories)
                        .musicScreenBackground()
                        .transition(.opacity)
                } else {
                    ScrollView {
                        VStack(spacing: AM.Spacing.s) {
                            if let message = viewModel.errorMessage ?? viewModel.favoritesErrorMessage {
                                LibraryLoadNotice(message: message)
                            }
                            libraryOverview(recentlyAddedSongs: recentlyAddedSongs, pinned: pinned, availableWidth: proxy.size.width)
                        }
                        .padding(.top, AM.Spacing.s)
                        .padding(.bottom, AM.Spacing.l)
                    }
                    .scrollIndicators(.hidden)
                    .smoothScrolling()
                    .musicScreenBackground()
                    // On the scroll view, not the stack, so the editor's list
                    // doesn't pull to refresh. `refreshLibraryAndWait()` plays
                    // the trigger tick itself.
                    .refreshable {
                        await refreshLibraryAndWait()
                    }
                    .transition(.opacity)
                }
            }
            .navigationTitle("Library")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                // The editor brings its own Done button.
                if !isEditingCategories {
                    ToolbarItem(placement: .topBarTrailing) {
                        LibraryToolbarActions(
                            compact: usesCompactToolbar,
                            onCreatePlaylist: {
                                AppHaptic.selection.play()
                                showCreateSheet = true
                            },
                            onEdit: beginEditingCategories,
                            onRefresh: refreshLibrary
                        )
                    }

                    ToolbarSpacer(.fixed, placement: .topBarTrailing)

                    ToolbarItem(placement: .topBarTrailing) {
                        AccountToolbarButton()
                    }
                }
            }
            .navigationDestination(for: Playlist.self) { playlist in
                PlaylistDetailView(playlist: playlist)
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                viewModel.fetchPlaylists()
                viewModel.fetchFavoriteSongs()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.protectedDataDidBecomeAvailableNotification)) { _ in
                viewModel.fetchPlaylists()
                viewModel.fetchFavoriteSongs()
            }
            .onAppear {
                viewModel.startObserving()
                favorites.loadIfNeeded()
                viewModel.fetchPlaylists()
                viewModel.fetchFavoriteSongs()
                recentSongsViewModel.loadIfNeeded()
            }
            .onChange(of: favorites.favoriteIDs) { _, _ in
                // Every star tap anywhere in the app fires this; LibraryView is a
                // tab root that is always alive, so coalesce rapid toggles into a
                // single refetch instead of fetching the whole list per tap.
                favoritesRefreshTask?.cancel()
                favoritesRefreshTask = Task { @MainActor in
                    try? await Task.sleep(for: .seconds(1))
                    guard !Task.isCancelled else { return }
                    viewModel.fetchFavoriteSongs(force: true)
                }
            }
            .sheet(isPresented: $showCreateSheet) {
                CreatePlaylistSheet()
            }
            // The model names Favourite Songs in the selected language, which
            // it cannot observe; Library is always mounted, so it relays it.
            .onChange(of: languageMode) { _, _ in
                viewModel.languageDidChange()
            }
        }
    }

    @ViewBuilder
    private func libraryOverview(recentlyAddedSongs: [Song], pinned: [Playlist], availableWidth: CGFloat) -> some View {
        if AM.Layout.usesWideCanvas(
            horizontalSizeClass: horizontalSizeClass,
            availableWidth: availableWidth
        ) {
            wideLibraryOverview(recentlyAddedSongs: recentlyAddedSongs, pinned: pinned)
        } else {
            compactLibraryOverview(recentlyAddedSongs: recentlyAddedSongs, pinned: pinned)
        }
    }

    /// Pins resolved against the loaded library, so a renamed playlist or a
    /// new cover shows without re-pinning; the stored copy covers a playlist
    /// that isn't loaded. Favourite Songs needs an account to open.
    private var pinnedPlaylists: [Playlist] {
        let live = Dictionary(
            viewModel.combinedPlaylists.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        return pinStore.playlists.compactMap { pinned in
            if pinned.isFavorites, !favorites.isAvailable { return nil }
            return live[pinned.id] ?? pinned
        }
    }

    private var pinAnimation: Animation? {
        reduceMotion ? nil : AppMotion.snap
    }

    private func compactLibraryOverview(recentlyAddedSongs: [Song], pinned: [Playlist]) -> some View {
        VStack(alignment: .leading, spacing: AM.Spacing.xxl) {
            // Pins sit right on top of the category list, as in Apple Music,
            // not a full section gap away from it.
            VStack(alignment: .leading, spacing: AM.Spacing.s) {
                if !pinned.isEmpty {
                    LibraryPinnedPlaylists(playlists: pinned, zoomNamespace: zoomNamespace)
                        .padding(.horizontal, AM.Spacing.screenMargin)
                        .transition(.opacity)
                }
                if !categoriesStore.visibleCategories.isEmpty {
                    libraryPrimaryLinks
                }
            }
            .animation(pinAnimation, value: pinned.isEmpty)

            if !recentlyAddedSongs.isEmpty {
                RecentlyAddedSection(songs: recentlyAddedSongs)
            }
        }
    }

    private func wideLibraryOverview(recentlyAddedSongs: [Song], pinned: [Playlist]) -> some View {
        VStack(alignment: .leading, spacing: AM.Spacing.xxl) {
            if let featuredPlaylist = featuredWidePlaylist {
                WideLibraryHero(
                    playlist: featuredPlaylist,
                    songs: featuredPlaylist.songListDTOs ?? viewModel.favoriteSongs
                )
            }

            HStack(alignment: .top, spacing: AM.Spacing.xxl) {
                // With nothing pinned and every category hidden, the column
                // goes, so Recently Added doesn't sit beside an empty gap.
                if !pinned.isEmpty || !categoriesStore.visibleCategories.isEmpty {
                    VStack(alignment: .leading, spacing: AM.Spacing.xxl) {
                        if !pinned.isEmpty {
                            LibraryOverviewGroup(title: String(localized: "Pinned")) {
                                LibraryPinnedPlaylists(playlists: pinned, zoomNamespace: zoomNamespace)
                            }
                            .transition(.opacity)
                        }
                        if !categoriesStore.visibleCategories.isEmpty {
                            LibraryOverviewGroup(title: String(localized: "Library")) {
                                libraryPrimaryLinksContent
                            }
                        }
                    }
                    .animation(pinAnimation, value: pinned.isEmpty)
                    .frame(
                        minWidth: AM.Layout.wideInspectorWidth,
                        idealWidth: AM.Layout.wideInspectorWidth,
                        maxWidth: 400
                    )
                }

                if !recentlyAddedSongs.isEmpty {
                    RecentlyAddedSection(songs: recentlyAddedSongs, horizontalPadding: 0, headerHorizontalPadding: 0)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
            }
            .frame(maxWidth: AM.Layout.wideContentMaxWidth, alignment: .topLeading)
            .padding(.horizontal, AM.Spacing.screenMargin)
            .accessibilityIdentifier("Library.WideOverview")
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }

    private var featuredWidePlaylist: Playlist? {
        // Without an account, Favourite Songs is empty and cannot open.
        let all = viewModel.allPlaylists(saved: savedStore.playlists)
            .filter { !$0.isFavorites || favorites.isAvailable }
        if let favoritesPlaylist = all.first(where: { $0.isFavorites }) {
            return favoritesPlaylist
        }
        if let saved = savedStore.playlists.first {
            return saved
        }
        return all.first
    }

    private var libraryPrimaryLinks: some View {
        libraryPrimaryLinksContent
            .padding(.horizontal, AM.Spacing.screenMargin)
    }

    private var libraryPrimaryLinksContent: some View {
        LibraryCategoryLinks(
            categories: categoriesStore.visibleCategories,
            viewModel: viewModel,
            zoomNamespace: zoomNamespace
        )
    }

    private func beginEditingCategories() {
        AppHaptic.selection.play()
        withOptionalAnimation(reduceMotion ? AppMotion.crossFade : AppMotion.standard) {
            isEditingCategories = true
        }
    }

    private func endEditingCategories() {
        withOptionalAnimation(reduceMotion ? AppMotion.crossFade : AppMotion.standard) {
            isEditingCategories = false
        }
    }

    /// Fire-and-forget variant for the toolbar button, which has no way to show
    /// progress and so has nothing to wait on.
    private func refreshLibrary() {
        AppHaptic.selection.play()
        favorites.loadIfNeeded()
        viewModel.fetchPlaylists(force: true)
        viewModel.fetchFavoriteSongs(force: true)
        recentSongsViewModel.refresh()
    }

    /// Awaitable variant for pull-to-refresh; keeps the refresh spinner alive
    /// until every library section has actually finished loading.
    private func refreshLibraryAndWait() async {
        AppHaptic.selection.play()
        favorites.loadIfNeeded()
        async let playlists: Void = viewModel.refreshAll()
        async let recents: Void = recentSongsViewModel.refreshSongs()
        _ = await (playlists, recents)
    }
}

private struct LibraryToolbarActions: View {
    var compact = false
    let onCreatePlaylist: () -> Void
    let onEdit: () -> Void
    let onRefresh: () -> Void

    var body: some View {
        ToolbarCapsuleMenu(accessibilityLabel: String(localized: "More Library Actions")) {
            Button(action: onCreatePlaylist) {
                Label("New Playlist", systemImage: "text.badge.plus")
            }
            Button(action: onEdit) {
                Label("Edit", systemImage: "pencil")
            }
            .accessibilityIdentifier("Library.edit")
            Button(action: onRefresh) {
                Label("Refresh Library", systemImage: "arrow.clockwise")
            }
        }
    }
}

private struct LibraryOverviewGroup<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: AM.Spacing.s) {
            Text(title)
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, AM.Spacing.s)

            content
                .padding(.horizontal, 0)
        }
    }
}

private struct WideLibraryHero: View {
    let playlist: Playlist
    let songs: [Song]

    var body: some View {
        HStack(alignment: .center, spacing: AM.Spacing.xxl) {
            PlaylistArtwork(playlist: playlist, cornerRadius: AM.Radius.hero)
                .frame(width: 220, height: 220)
                .clipShape(RoundedRectangle(cornerRadius: AM.Radius.hero, style: .continuous))
                .amShadow(AM.Shadow.heroPlaying)

            VStack(alignment: .leading, spacing: AM.Spacing.l) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(playlist.isFavorites ? "Favourite Songs" : "Featured Playlist")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                    Text(playlist.name)
                        .font(.largeTitle.bold())
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.74)
                    PlaylistSongCountLabel(playlist: playlist, fallbackText: String(localized: "Playlist"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                LibraryActionButtonRow {
                    Button {
                        if let first = playableSongs.first {
                            AppHaptic.selection.play()
                            PlaylistPlayback.playInOrder(first, from: playlist, context: playableSongs)
                        }
                    } label: {
                        LibraryActionButtonLabel(symbol: "play.fill", text: String(localized: "Play"))
                    }
                    .disabled(playableSongs.isEmpty)
                    .buttonStyle(PressableButtonStyle(scale: 0.96, dim: 0.82))

                    Button {
                        AppHaptic.selection.play()
                        PlaylistPlayback.playShuffled(from: playlist, songs: playableSongs)
                    } label: {
                        LibraryActionButtonLabel(symbol: "shuffle", text: String(localized: "Shuffle"))
                    }
                    .disabled(playableSongs.isEmpty)
                    .buttonStyle(PressableButtonStyle(scale: 0.96, dim: 0.82))

                    NavigationLink(destination: DeferredView { PlaylistDetailView(playlist: playlist) }) {
                        Image(systemName: "chevron.right")
                            .font(AM.Font.chevron)
                            .foregroundStyle(Color.appAccent)
                            .frame(width: 46, height: 46)
                            .background(Color.appControlInactiveFill, in: Circle())
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.94, dim: 0.78, haptic: .selection))
                    .accessibilityLabel("Open \(playlist.name)")
                    .accessibilityHint("Shows playlist details.")
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        }
        .padding(AM.Spacing.xl)
        .background(Color.appSecondaryBackground, in: RoundedRectangle(cornerRadius: AM.Radius.hero, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: AM.Radius.hero, style: .continuous)
                .strokeBorder(Color.appDivider.opacity(0.7), lineWidth: 0.7)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("Library.WideHero")
    }

    private var playableSongs: [Song] {
        let direct = playlist.songListDTOs ?? []
        return direct.isEmpty ? songs : direct
    }
}

struct LibrarySongsView: View {
    @State private var viewModel = LibrarySongsViewModel()
    @Environment(\.appReduceMotion) private var reduceMotion
    @State private var prefetchedIDs: [String] = []

    var body: some View {
        let songs = viewModel.displayedSongs
        let isSearching = !viewModel.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        List {
            if viewModel.isLoading, songs.isEmpty {
                skeletonRows
            } else if songs.isEmpty, isSearching, viewModel.isSearchingRemotely {
                // Not "No Results" yet: the server has not answered.
                skeletonRows
            } else if songs.isEmpty {
                emptyState(isSearching: isSearching)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.98)))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            } else {
                Section {
                    actionButtons
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                Section {
                    ForEach(songs) { song in
                        Button {
                            play(song)
                        } label: {
                            SongRow(song: song, size: .regular, showsArtwork: true)
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                                .songRowAccessibility(song: song) {
                                    play(song)
                                }
                        }
                        .id(song.id)
                        .buttonStyle(PressableButtonStyle(scale: 0.985, dim: 0.78, haptic: .selection))
                        .accessibilityHint("Starts playback.")
                        .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                        .listRowBackground(Color.clear)
                        .onAppear {
                            viewModel.loadMoreIfNeeded(current: song)
                        }
                    }
                    if viewModel.isLoadingMore {
                        HStack {
                            Spacer()
                            ProgressView()
                                .controlSize(.regular)
                            Spacer()
                        }
                        .frame(height: 44)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .smoothScrolling()
        .musicScreenBackground()
        .navigationTitle("Songs")
        .navigationBarTitleDisplayMode(.large)
        .searchable(
            text: $viewModel.searchText,
            prompt: "Search Songs"
        )
        .secondarySearchBehavior()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                sortMenu
            }
        }
        .refreshableWithTick { await viewModel.refreshSongs() }
        .task {
            viewModel.loadIfNeeded()
        }
        // Diffing on displayedSongs (Equatable) avoids allocating the prefix
        // id array on every body eval; it only builds when the list changes.
        .onChange(of: viewModel.displayedSongs) { _, newSongs in
            let visible = Array(newSongs.prefix(18))
            let ids = visible.map(\.id)
            guard ids != prefetchedIDs else { return }
            prefetchedIDs = ids
            ArtworkPrefetcher.shared.prefetchSongs(
                visible,
                limit: 18,
                reason: "library visible songs",
                variant: .row
            )
        }
        .onDisappear {
            ArtworkPrefetcher.shared.cancel(reason: "library visible songs")
        }
    }

    private func play(_ song: Song) {
        AppHaptic.selection.play()
        AudioPlayerManager.shared.play(song: song, context: viewModel.playbackQueue(for: song))
    }

    private var sortMenu: some View {
        Menu {
            ForEach(LibrarySongSort.allCases) { sort in
                Button {
                    AppHaptic.selection.play()
                    viewModel.sort = sort
                } label: {
                    Label(sort.title, systemImage: viewModel.sort == sort ? "checkmark" : sort.symbol)
                }
            }
        } label: {
            Label("Sort Songs", systemImage: "arrow.up.arrow.down")
                .font(.headline)
                .foregroundStyle(Color.appAccent)
                .frame(width: 44, height: 44)
                .labelStyle(.iconOnly)
                .contentShape(Circle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.88, dim: 0.72, haptic: .selection))
    }

    private var actionButtons: some View {
        LibraryActionButtonRow {
            Button {
                let queue = viewModel.playbackQueue
                if let first = queue.first {
                    AudioPlayerManager.shared.playInOrder(song: first, context: queue)
                }
            } label: {
                LibraryActionButtonLabel(symbol: "play.fill", text: String(localized: "Play"))
            }
            .buttonStyle(PressableButtonStyle(scale: 0.96, dim: 0.75, haptic: .commit))
            Button {
                AudioPlayerManager.shared.playShuffled(from: viewModel.playbackQueue)
            } label: {
                LibraryActionButtonLabel(symbol: "shuffle", text: String(localized: "Shuffle"))
            }
            .buttonStyle(PressableButtonStyle(scale: 0.96, dim: 0.75, haptic: .commit))
        }
    }

    private func emptyState(isSearching: Bool) -> some View {
        VStack(spacing: AM.Spacing.l) {
            MusicEmptyState(title: emptyTitle(isSearching: isSearching), message: emptyMessage(isSearching: isSearching))

            if viewModel.loadFailed, !isSearching {
                MusicEmptyActionButton(title: String(localized: "Try Again")) {
                    AppHaptic.selection.play()
                    viewModel.refresh()
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 360)
    }

    private func emptyTitle(isSearching: Bool) -> String {
        if isSearching { return String(localized: "No Results") }
        if viewModel.loadFailed { return String(localized: "Couldn't Load Songs") }
        return String(localized: "No Songs")
    }

    private func emptyMessage(isSearching: Bool) -> String {
        if isSearching { return String(localized: "Try another song or artist.") }
        if viewModel.loadFailed { return String(localized: "Check your connection and try again.") }
        return String(localized: "Songs you load from Twins Karaoke will appear here.")
    }

    private var skeletonRows: some View {
        CenteredLoadingView()
            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}

struct PlaylistsGridScreen: View {
    let viewModel: PlaylistsViewModel
    /// Supplied by LibraryView, which owns the NavigationStack.
    let zoomNamespace: Namespace.ID
    private let userManager = UserPlaylistsManager.shared
    private let favorites = FavoritesManager.shared
    @Environment(\.appReduceMotion) private var reduceMotion
    @State private var showCreateSheet = false
    @State private var searchText = ""
    let cols = AM.Layout.playlistGridColumns

    /// Observed, unlike the keychain: a sign-in or sign-out while this screen
    /// is on the stack shows or hides New Playlist straight away.
    private var isLoggedIn: Bool {
        userManager.isAvailable
    }

    var body: some View {
        // Favourite Songs lives in the account. Signed out it can only show
        // "0 songs" and open onto a list that cannot load, so it is left out
        // here as it already is from the pinned shelf.
        let all = viewModel.combinedPlaylists.filter { !$0.isFavorites || favorites.isAvailable }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayed = query.isEmpty ? all : all.filter { playlist in
            playlist.name.localizedCaseInsensitiveContains(query)
        }
        let content = PlaylistsGridContent.resolve(
            isLoading: viewModel.isLoading || userManager.isLoading,
            hasPlaylists: !all.isEmpty,
            hasMatches: !displayed.isEmpty,
            isSignedIn: favorites.isAvailable,
            loadFailed: viewModel.errorMessage != nil
        )
        ScrollView {
            Group {
                switch content {
                case .loading:
                    PlaylistsSkeletonView()
                case .signInRequired:
                    // Signed out, "playlists you add will appear here" promises
                    // something this screen cannot do: creating one needs an
                    // account. Same wording as Add to Playlist.
                    SignInRequiredState(
                        title: String(localized: "Sign In to Use Playlists"),
                        message: String(localized: "Sign in from Account to create playlists and add songs to them.")
                    )
                    .frame(maxWidth: .infinity, minHeight: 360)
                    .padding(.top, 48)
                case .loadFailed:
                    VStack(spacing: AM.Spacing.l) {
                        MusicEmptyState(
                            title: String(localized: "Couldn't Load Playlists"),
                            message: viewModel.errorMessage ?? String(localized: "Check your connection and try again.")
                        )
                        MusicEmptyActionButton(title: String(localized: "Try Again")) {
                            viewModel.fetchPlaylists(force: true)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 360)
                    .padding(.top, 48)
                case .noPlaylists:
                    MusicEmptyState(
                        title: String(localized: "No Playlists"),
                        message: String(localized: "Playlists you add will appear here.")
                    )
                    .frame(maxWidth: .infinity, minHeight: 360)
                    .padding(.top, 48)
                case let .noResults(showsLoadNotice):
                    if showsLoadNotice, let message = viewModel.errorMessage {
                        LibraryLoadNotice(message: message)
                            .padding(.top, AM.Spacing.s)
                    }
                    MusicEmptyState(
                        title: String(localized: "No Results"),
                        message: String(localized: "Try another playlist name.")
                    )
                    .frame(maxWidth: .infinity, minHeight: 360)
                    .padding(.top, 48)
                case let .playlists(showsLoadNotice):
                    if showsLoadNotice, let message = viewModel.errorMessage {
                        LibraryLoadNotice(message: message)
                            .padding(.top, AM.Spacing.s)
                    }
                    LazyVGrid(columns: cols, spacing: AM.Spacing.l) {
                        ForEach(displayed) { playlist in
                            ZoomNavigationLink(id: playlist.id, in: zoomNamespace) {
                                PlaylistDetailView(playlist: playlist)
                            } label: {
                                PlaylistGridCell(
                                    playlist: playlist,
                                    prefersDetailCount: true
                                )
                            }
                            .buttonStyle(PressableButtonStyle())
                            .contextMenu {
                                PlaylistActionsMenuItems(playlist: playlist, songs: playlist.songListDTOs ?? [])
                            } preview: {
                                PlaylistContextPreview(playlist: playlist)
                            }
                        }
                    }
                    .padding(.horizontal, AM.Spacing.screenMargin)
                    .padding(.vertical, AM.Spacing.m)
                }
            }
        }
        .smoothScrolling()
        // The failure copy promises a pull to refresh.
        .refreshableWithTick {
            async let accountPlaylists: Void = userManager.refreshPlaylists()
            async let playlists: Void = viewModel.refreshAll()
            _ = await (accountPlaylists, playlists)
        }
        .navigationTitle("Playlists")
        // Inline, matching PlaylistListView. A large title has to collapse into
        // the bar when this screen pushes, and the zoom transition leaves the
        // screen on display while that happens — so the title visibly slid up
        // on open and sprang back on return. Nothing to collapse, nothing to
        // animate. PlaylistListView pushes the same detail view and never
        // showed the bounce, because it was already inline.
        .navigationBarTitleDisplayMode(.inline)
        .searchable(
            text: $searchText,
            prompt: "Search Playlists"
        )
        .secondarySearchBehavior()
        .toolbar {
            if isLoggedIn {
                ToolbarItem(placement: .topBarTrailing) {
                    ToolbarIconButton(
                        systemImage: "plus",
                        accessibilityLabel: String(localized: "New Playlist"),
                        foregroundColor: .appAccent
                    ) {
                        showCreateSheet = true
                    }
                }
            }
        }
        // No favourites refetch of its own: this screen is only ever pushed
        // from LibraryView, which stays mounted beneath it, shares this view
        // model and already refetches on every star change.
        .task { userManager.loadIfNeeded() }
        .sheet(isPresented: $showCreateSheet) {
            CreatePlaylistSheet()
        }
    }
}

struct PlaylistGridCell: View {
    let playlist: Playlist
    var width: CGFloat?
    var prefersDetailCount = true
    var body: some View {
        VStack(alignment: .leading, spacing: AM.Spacing.s) {
            artwork
                .clipShape(RoundedRectangle(cornerRadius: AM.Radius.card, style: .continuous))
            // Same two-level structure as MusicGridCard: the label pair sits
            // tight and is set away from the artwork as a unit.
            VStack(alignment: .leading, spacing: 2) {
                TileTitleText(text: playlist.name)
                PlaylistSongCountLabel(
                    playlist: playlist,
                    fallbackText: prefersDetailCount ? nil : String(localized: "Playlist"),
                    prefersDetailCount: prefersDetailCount
                )
                .font(AM.Font.tileCaption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
        }
        .frame(width: width, alignment: .leading)
        .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
        .contentShape(Rectangle())
    }

    @ViewBuilder private var artwork: some View {
        if let width {
            PlaylistArtwork(playlist: playlist, cornerRadius: AM.Radius.card)
                .frame(width: width, height: width)
        } else {
            PlaylistArtwork(playlist: playlist, cornerRadius: AM.Radius.card)
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: .infinity)
        }
    }
}

struct RecentlyAddedSection: View {
    let songs: [Song]
    var horizontalPadding: CGFloat = AM.Spacing.screenMargin
    var headerHorizontalPadding: CGFloat = AM.Spacing.screenMargin
    private let cols = AM.Layout.songGridColumns
    var body: some View {
        VStack(alignment: .leading, spacing: AM.Spacing.sectionHeaderGap) {
            AMSectionHeader(String(localized: "Recently Added"), horizontalPadding: headerHorizontalPadding)
            LazyVGrid(columns: cols, spacing: AM.Spacing.xl) {
                ForEach(songs) { song in
                    MusicGridCard(song: song, context: songs, fillsWidth: true)
                }
            }
            .padding(.horizontal, horizontalPadding)
            .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct PlaylistContextPreview: View {
    let playlist: Playlist

    var body: some View {
        ContextPreviewCard {
            PlaylistArtwork(playlist: playlist, cornerRadius: AM.Radius.hero)
                .frame(width: 220, height: 220)
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(playlist.name)
                    .font(AM.Font.tileTitle)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                PlaylistSongCountLabel(playlist: playlist, fallbackText: String(localized: "Playlist"))
                    .font(AM.Font.tileCaption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

struct PlaylistsSkeletonView: View {
    var body: some View {
        CenteredLoadingView(label: String(localized: "Loading playlists"))
    }
}
