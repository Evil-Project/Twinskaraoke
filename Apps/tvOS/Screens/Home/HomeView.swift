import SwiftUI

struct HomeView: View {
    let onPlay: (Song, [Song]) -> Void

    @Environment(AudioManager.self) private var audioManager
    @State private var viewModel = HomeViewModel()
    @State private var songToAdd: Song?

    var body: some View {
        Group {
            if viewModel.trending.isEmpty && viewModel.latest.isEmpty {
                HomeFeedStatus(isLoading: viewModel.isLoading, error: viewModel.loadError, retry: viewModel.fetch)
            } else {
                content
            }
        }
        .onAppear { viewModel.fetch() }
        .addToPlaylistSheet(song: $songToAdd)
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 56) {
                if !viewModel.trending.isEmpty {
                    shelf(title: String(localized: "Trending"), subtitle: String(localized: "What everyone's singing"), songs: viewModel.trending)
                }
                if !viewModel.latest.isEmpty {
                    shelf(title: String(localized: "New Releases"), subtitle: String(localized: "Fresh from the catalog"), songs: viewModel.latest)
                }
                if viewModel.loadError != nil || viewModel.isLoading {
                    HomeFeedNotice(isLoading: viewModel.isLoading, retry: viewModel.fetch)
                        .padding(.horizontal, 80)
                }
            }
            .padding(.vertical, 60)
        }
    }

    private func shelf(title: String, subtitle: String, songs: [Song]) -> some View {
        VStack(alignment: .leading, spacing: 24) {
            TVSectionHeader(title: title, subtitle: subtitle)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 80)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 40) {
                    ForEach(songs) { song in
                        let isCurrent = audioManager.currentSong?.id == song.id
                        TVSongCard(
                            song: song,
                            isCurrent: isCurrent,
                            isPlaying: isCurrent && audioManager.isPlaying
                        ) {
                            onPlay(song, songs)
                        }
                        .contextMenu {
                            TVAddToPlaylistMenuButton(song: song, selection: $songToAdd)
                        }
                    }
                }
                .padding(.horizontal, 80)
                .padding(.vertical, 20)
            }
        }
    }
}
