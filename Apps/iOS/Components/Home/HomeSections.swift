import SwiftUI

struct PlaylistCarousel: View {
    @Namespace private var zoomNamespace
    /// Localizable: every caller passes a literal. The destination needs a
    /// resolved `String` for its navigation title, which `String(localized:)`
    /// gives us from the same value.
    let title: String
    let playlists: [Playlist]
    var isLoadingMore: Bool = false
    var onAppearItem: ((Playlist) -> Void)?
    var apiURL: ((Int, Int) -> String)?
    var horizontalPadding: CGFloat = AM.Spacing.screenMargin
    @State private var availableWidth: CGFloat = 390
    /// Grows the shelf with the text size; see AM.Layout.shelfLabelAllowance.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var labelAllowance: CGFloat =
        AM.Layout.shelfLabelAllowance

    var body: some View {
        GeometryReader { proxy in
            let tileWidth = AM.Layout.shelfTileWidth(for: proxy.size.width, accessibilityText: dynamicTypeSize.isAccessibilitySize)
            VStack(alignment: .leading, spacing: AM.Spacing.sectionHeaderGap) {
                AMSectionHeader(
                    title,
                    destination: PlaylistListView(
                        title: title,
                        playlists: playlists,
                        apiURL: apiURL
                    ),
                    horizontalPadding: horizontalPadding
                )
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: AM.Spacing.l) {
                        ForEach(playlists) { playlist in
                            ZoomNavigationLink(id: playlist.id, in: zoomNamespace) {
                                PlaylistDetailView(playlist: playlist)
                            } label: {
                                PlaylistGridCell(playlist: playlist, width: tileWidth)
                            }
                            .buttonStyle(PressableButtonStyle(scale: 0.96, dim: 0.78, haptic: .selection))
                            .contextMenu {
                                PlaylistActionsMenuItems(playlist: playlist, songs: playlist.songListDTOs ?? [])
                            } preview: {
                                PlaylistContextPreview(playlist: playlist)
                            }
                            .onAppear { onAppearItem?(playlist) }
                        }
                        if isLoadingMore {
                            ProgressView()
                                .controlSize(.regular)
                                .frame(width: 60, height: tileWidth)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollIndicators(.hidden)
                .musicShelfScrolling(horizontalMargin: horizontalPadding)
            }
        }
        .trackingWidth(into: $availableWidth)
        .frame(height: AM.Layout.mediaShelfHeight(
            tileWidth: AM.Layout.shelfTileWidth(for: availableWidth, accessibilityText: dynamicTypeSize.isAccessibilitySize),
            labelAllowance: labelAllowance,
            accessibilityText: dynamicTypeSize.isAccessibilitySize,
            twoLineTitles: true
        ))
    }
}

struct HomeSongSection: View {
    let title: String
    let songs: [Song]
    var horizontalPadding: CGFloat = AM.Spacing.screenMargin
    @State private var availableWidth: CGFloat = 390
    /// Grows the shelf with the text size; see AM.Layout.shelfLabelAllowance.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var labelAllowance: CGFloat =
        AM.Layout.shelfLabelAllowance

    init(
        title: String,
        songs: [Song],
        horizontalPadding: CGFloat = AM.Spacing.screenMargin
    ) {
        self.title = title
        self.songs = songs
        self.horizontalPadding = horizontalPadding
    }

    var body: some View {
        GeometryReader { proxy in
            let tileWidth = AM.Layout.shelfTileWidth(for: proxy.size.width, accessibilityText: dynamicTypeSize.isAccessibilitySize)
            VStack(alignment: .leading, spacing: AM.Spacing.sectionHeaderGap) {
                AMSectionHeader(
                    title,
                    destination: BrowseSongCollectionView(title: title, songs: songs),
                    horizontalPadding: horizontalPadding
                )
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: AM.Spacing.l) {
                        ForEach(songs) { song in
                            MusicGridCard(
                                song: song,
                                context: songs,
                                width: tileWidth,
                                accessibilityIdentifier: "HomeSongSection.\(title).\(song.id)"
                            )
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollIndicators(.hidden)
                .musicShelfScrolling(horizontalMargin: horizontalPadding)
            }
        }
        .trackingWidth(into: $availableWidth)
        .frame(height: AM.Layout.mediaShelfHeight(
            tileWidth: AM.Layout.shelfTileWidth(for: availableWidth, accessibilityText: dynamicTypeSize.isAccessibilitySize),
            labelAllowance: labelAllowance,
            accessibilityText: dynamicTypeSize.isAccessibilitySize
        ))
    }
}

struct WideSongListPanel: View {
    let title: String
    let songs: [Song]

    var body: some View {
        VStack(alignment: .leading, spacing: AM.Spacing.sectionHeaderGap) {
            // The panel supplies its own margins, so the header adds none.
            AMSectionHeader(
                title,
                destination: BrowseSongCollectionView(title: title, songs: songs),
                horizontalPadding: 0
            )
            LazyVStack(spacing: 0) {
                ForEach(songs) { song in
                    // One view per element, so SwiftUI can take the row
                    // identities from the ids.
                    VStack(spacing: 0) {
                        Button {
                            AppHaptic.selection.play()
                            AudioPlayerManager.shared.play(song: song, context: songs)
                        } label: {
                            SongRow(song: song, size: .compact)
                        }
                        .buttonStyle(.plain)
                        if song.id != songs.last?.id {
                            Divider().padding(.leading, 56)
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
    }
}

struct LatestSingleSection: View {
    let song: Song
    let context: [Song]
    var horizontalPadding: CGFloat = AM.Spacing.screenMargin
    @State private var showAddToPlaylist = false

    var body: some View {
        VStack(alignment: .leading, spacing: AM.Spacing.sectionHeaderGap) {
            AMSectionHeader(String(localized: "Latest Single"), horizontalPadding: horizontalPadding)
            Button {
                play()
            } label: {
                HStack(spacing: AM.Spacing.m) {
                    RemoteArtworkImage(
                        url: song.thumbnailURL ?? song.imageURL,
                        cornerRadius: AM.Radius.card,
                        lowResURL: song.rowImageURL
                    )
                    .frame(width: 92, height: 92)
                    .clipShape(RoundedRectangle(cornerRadius: AM.Radius.card, style: .continuous))
                    .amShadow(AM.Shadow.card)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(song.title)
                            .font(.headline)
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                        Text(song.displayArtist)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                        Label("Play Latest Release", systemImage: "play.fill")
                            .font(.caption.bold())
                            .foregroundStyle(Color.appAccent)
                            .padding(.top, 4)
                    }
                    Spacer(minLength: 12)
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: AM.Radius.sheet, style: .continuous)
                        .fill(Color.appSecondaryBackground)
                )
            }
            .buttonStyle(PressableButtonStyle())
            .contextMenu {
                SongActionsMenuItems(song: song) {
                    showAddToPlaylist = true
                }
            } preview: {
                SongContextPreview(song: song)
            }
            .sheet(isPresented: $showAddToPlaylist) {
                AddToPlaylistSheet(song: song)
            }
            .padding(.horizontal, horizontalPadding)
        }
    }

    private func play() {
        AppHaptic.selection.play()
        AudioPlayerManager.shared.play(song: song, context: context)
    }
}

#Preview("Home Sections") {
    NavigationStack {
        ScrollView {
            VStack(alignment: .leading, spacing: AM.Spacing.xxl) {
                HomeSongSection(
                    title: String(localized: "Made for You"),
                    songs: UIPreviewFixtures.sampleSongs
                )
                LatestSingleSection(
                    song: UIPreviewFixtures.sampleSong,
                    context: UIPreviewFixtures.sampleSongs
                )
            }
            .padding(.vertical, AM.Spacing.l)
        }
        .musicScreenBackground()
    }
}
