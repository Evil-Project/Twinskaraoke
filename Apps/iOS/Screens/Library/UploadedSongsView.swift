import SwiftUI

struct UploadedSongsView: View {
    @State private var viewModel = UploadedSongsViewModel()
    @Environment(\.appReduceMotion) private var reduceMotion
    @State private var prefetchedIDs: [String] = []
    @State private var isAddingSong = false
    @State private var editingSong: Song?
    @State private var deletingSong: Song?

    /// Created here, on first use, rather than at launch.
    private var uploads: SongUploadController { .shared }

    var body: some View {
        let songs = viewModel.displayedSongs
        let isSearching = !viewModel.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        List {
            if !uploads.uploads.isEmpty {
                Section {
                    UploadProgressBanner(controller: uploads)
                        .listRowInsets(EdgeInsets(top: 0, leading: AM.Spacing.screenMargin, bottom: 0, trailing: AM.Spacing.screenMargin))
                        .listRowBackground(Color.clear)
                }
            }

            if viewModel.isLoading, songs.isEmpty {
                loadingRow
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
                        .modifier(UploadedSongRowActions(song: song, edit: beginEditing, delete: beginDeleting))
                        .environment(
                            \.uploadedSongMenuActions,
                            UploadedSongMenuActions(edit: beginEditing, delete: beginDeleting)
                        )
                        .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                        .listRowBackground(Color.clear)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .smoothScrolling()
        .musicScreenBackground()
        .navigationTitle("Uploaded")
        .navigationBarTitleDisplayMode(.large)
        .searchable(
            text: $viewModel.searchText,
            prompt: "Search Uploads"
        )
        .secondarySearchBehavior()
        .toolbar {
            if viewModel.isSignedIn {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        AppHaptic.selection.play()
                        isAddingSong = true
                    } label: {
                        Label("Upload Song", systemImage: "plus")
                    }
                    .keyboardShortcut("u", modifiers: .command)
                    .accessibilityIdentifier("Uploads.Add")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                sortMenu
            }
        }
        .sheet(isPresented: $isAddingSong) {
            UploadSongSheet()
        }
        .onChange(of: uploads.completedUploads) {
            Task { await viewModel.refresh() }
        }
        .modifier(UploadCompletionFeedback(controller: uploads))
        .modifier(UploadedSongManagement(viewModel: viewModel, editing: $editingSong, deleting: $deletingSong))
        .refreshableWithTick { await viewModel.refresh() }
        .task {
            viewModel.loadIfNeeded()
        }
        // Diffing on displayedSongs (Equatable, id-only ==) avoids allocating
        // the prefix id array on every body eval; it only builds when the list changes.
        .onChange(of: viewModel.displayedSongs) { _, newSongs in
            let visible = Array(newSongs.prefix(18))
            let ids = visible.map(\.id)
            guard ids != prefetchedIDs else { return }
            prefetchedIDs = ids
            ArtworkPrefetcher.shared.prefetchSongs(
                visible,
                limit: 18,
                reason: "uploaded visible songs",
                variant: .row
            )
        }
        .onDisappear {
            ArtworkPrefetcher.shared.cancel(reason: "uploaded visible songs")
        }
        .accessibilityIdentifier("Library.UploadedSongs")
    }

    private func beginEditing(_ song: Song) {
        AppHaptic.selection.play()
        editingSong = song
    }

    private func beginDeleting(_ song: Song) {
        AppHaptic.selection.play()
        deletingSong = song
    }

    private func play(_ song: Song) {
        AppHaptic.selection.play()
        AudioPlayerManager.shared.play(song: song, context: viewModel.playbackQueue)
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
            Label("Sort Uploaded Songs", systemImage: "arrow.up.arrow.down")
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
            .accessibilityLabel("Play uploaded songs")

            Button {
                AudioPlayerManager.shared.playShuffled(from: viewModel.playbackQueue)
            } label: {
                LibraryActionButtonLabel(symbol: "shuffle", text: String(localized: "Shuffle"))
            }
            .buttonStyle(PressableButtonStyle(scale: 0.96, dim: 0.75, haptic: .commit))
            .accessibilityLabel("Shuffle uploaded songs")
        }
    }

    private func emptyState(isSearching: Bool) -> some View {
        VStack(spacing: AM.Spacing.l) {
            MusicEmptyState(title: emptyTitle(isSearching: isSearching), message: emptyMessage(isSearching: isSearching))

            if viewModel.requiresSignIn, !isSearching {
                SignInEmptyStateLink()
            } else if viewModel.loadFailed {
                MusicEmptyActionButton(title: String(localized: "Try Again")) {
                    Task {
                        await viewModel.refresh()
                    }
                }
            } else if viewModel.isSignedIn, !isSearching {
                MusicEmptyActionButton(title: String(localized: "Upload a Song")) {
                    isAddingSong = true
                }
                .accessibilityIdentifier("Uploads.EmptyUpload")
            }
        }
        .frame(maxWidth: .infinity, minHeight: 360)
    }

    private func emptyTitle(isSearching: Bool) -> String {
        if isSearching { return String(localized: "No Results") }
        if viewModel.requiresSignIn { return String(localized: "Sign In Required") }
        if viewModel.loadFailed { return String(localized: "Couldn't Load Uploads") }
        return String(localized: "No Uploads")
    }

    private func emptyMessage(isSearching: Bool) -> String {
        if isSearching { return String(localized: "Try another song or artist.") }
        if viewModel.requiresSignIn {
            return String(localized: "Sign in from Account to see the songs you've uploaded, then pull to refresh.")
        }
        if viewModel.loadFailed { return String(localized: "Check your connection and try again.") }
        return String(localized: "Songs you upload will appear here.")
    }

    private var loadingRow: some View {
        CenteredLoadingView()
            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}
