import SwiftUI

/// Library's category list: one link per category, in the order given. Library
/// passes the categories `LibraryCategoriesStore` keeps shown.
struct LibraryCategoryLinks: View {
    let categories: [LibraryCategory]
    let viewModel: PlaylistsViewModel
    /// Supplied by LibraryView, which owns the NavigationStack.
    let zoomNamespace: Namespace.ID

    var body: some View {
        VStack(spacing: 0) {
            ForEach(categories) { category in
                link(for: category, showsDivider: category != categories.last)
            }
        }
    }

    /// The destination is a closure, built on push: each screen behind these
    /// links owns a `@State` view model, and building all of them on every
    /// Library update allocated and discarded each model every time.
    @ViewBuilder
    private func link(for category: LibraryCategory, showsDivider: Bool) -> some View {
        NavigationLink {
            DeferredView { destination(for: category) }
        } label: {
            LibraryRow(icon: category.systemImage, color: .appAccent, title: category.title)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.985, dim: 0.78, haptic: .selection))

        if showsDivider {
            LibraryLinkSeparator()
        }
    }

    @ViewBuilder
    private func destination(for category: LibraryCategory) -> some View {
        switch category {
        case .playlists: PlaylistsGridScreen(viewModel: viewModel, zoomNamespace: zoomNamespace)
        case .setlists: SetlistsView()
        case .artists: ArtistsView()
        case .songs: LibrarySongsView()
        case .downloaded: DownloadedSongsView()
        case .uploaded: UploadedSongsView()
        case .artGallery: ArtGalleryView()
        case .videoGallery: VideoGalleryView()
        case .randomSongs: RandomSongsView()
        }
    }
}

private struct LibraryLinkSeparator: View {
    var body: some View {
        Rectangle()
            .fill(Color.appDivider)
            .frame(height: 0.5)
            .padding(.leading, 44)
    }
}
