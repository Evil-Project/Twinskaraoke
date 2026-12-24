import SwiftUI

struct WideHomeHero: View {
    let song: Song?
    let context: [Song]
    let latestRelease: (song: Song, context: [Song])?
    let playlist: Playlist?
    let shuffleMix: HomeShuffleMix?

    var body: some View {
        HStack(alignment: .top, spacing: AM.Spacing.xxl) {
            WideSongHeroCard(
                eyebrow: String(localized: "Listen Now"),
                title: song?.title ?? playlist?.name ?? "Twinskaraoke",
                subtitle: song?.displayArtist.isEmpty == false ? song?.displayArtist ?? "" : String(localized: "Fresh karaoke picks for your next session"),
                song: song,
                context: context,
                playlist: playlist
            )
            .frame(minWidth: 0, maxWidth: .infinity)

            VStack(alignment: .leading, spacing: AM.Spacing.m) {
                WideHeroModuleTitle(title: String(localized: "Start Here"))
                if let latestRelease {
                    WideHeroActionRow(
                        systemImage: "play.fill",
                        title: String(localized: "Play Latest"),
                        subtitle: latestRelease.song.title
                    ) {
                        AppHaptic.selection.play()
                        AudioPlayerManager.shared.play(song: latestRelease.song, context: latestRelease.context)
                    }
                }
                if let playlist {
                    NavigationLink(destination: DeferredView { PlaylistDetailView(playlist: playlist) }) {
                        WideHeroActionRowContent(
                            systemImage: "music.note.list",
                            title: String(localized: "Open Top Pick"),
                            subtitle: playlist.name
                        )
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.98, dim: 0.78, haptic: .selection))
                }
                if let shuffleMix {
                    WideHeroActionRow(
                        systemImage: "shuffle",
                        title: String(localized: "Shuffle Mix"),
                        subtitle: shuffleMix.listName
                    ) {
                        AppHaptic.selection.play()
                        AudioPlayerManager.shared.playShuffled(from: shuffleMix.songs)
                    }
                }
            }
            .frame(width: AM.Layout.wideInspectorWidth, alignment: .topLeading)
        }
        .frame(minHeight: 286)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("Home.WideHero")
    }
}

private extension HomeShuffleMix {
    /// The shelf title of the list it shuffles.
    var listName: String {
        switch self {
        case .madeForYou: String(localized: "Made for You")
        case .trendingThisWeek: String(localized: "Trending This Week")
        }
    }
}

struct WideNewHero: View {
    let primary: Song?
    /// The 7-day trending list. The Trending Now row plays its top song with
    /// the rest of the list queued after it.
    let trending: [Song]
    let context: [Song]
    let playlist: Playlist?

    var body: some View {
        HStack(alignment: .top, spacing: AM.Spacing.xxl) {
            WideSongHeroCard(
                eyebrow: String(localized: "New Music"),
                title: primary?.title ?? String(localized: "New"),
                subtitle: primary?.displayArtist.isEmpty == false ? primary?.displayArtist ?? "" : String(localized: "The newest songs and latest releases"),
                song: primary,
                context: context,
                playlist: playlist
            )
            .frame(minWidth: 0, maxWidth: .infinity)

            VStack(alignment: .leading, spacing: AM.Spacing.m) {
                WideHeroModuleTitle(title: String(localized: "Fresh Picks"))
                if let primary {
                    WideHeroSongRow(song: primary, context: context, label: String(localized: "Featured Release"))
                }
                if let topTrending = trending.first {
                    WideHeroSongRow(song: topTrending, context: trending, label: String(localized: "Trending Now"))
                }
                if let playlist {
                    NavigationLink(destination: DeferredView { PlaylistDetailView(playlist: playlist) }) {
                        WideHeroActionRowContent(
                            systemImage: "square.grid.2x2.fill",
                            title: String(localized: "New This Week"),
                            subtitle: playlist.name
                        )
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.98, dim: 0.78, haptic: .selection))
                }
            }
            .frame(width: AM.Layout.wideInspectorWidth, alignment: .topLeading)
        }
        .frame(minHeight: 286)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("New.WideHero")
    }
}

private struct WideSongHeroCard: View {
    let eyebrow: String
    let title: String
    let subtitle: String
    let song: Song?
    let context: [Song]
    let playlist: Playlist?
    @ScaledMetric(relativeTo: .title2) private var heroMinHeight: CGFloat = 286

    var body: some View {
        Button {
            play()
        } label: {
            ZStack(alignment: .bottomLeading) {
                heroArtwork
                LinearGradient(
                    colors: [
                        Color.black.opacity(0.08),
                        Color.black.opacity(0.18),
                        Color.black.opacity(0.68),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)

                HStack(alignment: .bottom, spacing: AM.Spacing.xl) {
                    VStack(alignment: .leading, spacing: AM.Spacing.s) {
                        Text(verbatim: eyebrow)
                            .font(AM.Font.eyebrow)
                            .foregroundStyle(.white.opacity(0.72))
                            .textCase(.uppercase)
                        Text(verbatim: title)
                            .font(AM.Font.screenTitle)
                            .foregroundStyle(.white)
                            .lineLimit(2)
                            .minimumScaleFactor(0.72)
                        Text(verbatim: subtitle)
                            .font(AM.Font.rowSubtitle)
                            .foregroundStyle(.white.opacity(0.82))
                            .lineLimit(2)
                    }
                    Spacer(minLength: AM.Spacing.l)
                    Image(systemName: "play.fill")
                        .font(AM.Font.groupHeader)
                        .foregroundStyle(.black)
                        .frame(width: 54, height: 54)
                        .background(.white, in: Circle())
                        .shadow(color: .black.opacity(0.22), radius: 12, y: 5)
                        .accessibilityHidden(true)
                }
                .padding(AM.Spacing.xl)
            }
            .frame(minHeight: heroMinHeight)
            .clipShape(RoundedRectangle(cornerRadius: AM.Radius.hero, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: AM.Radius.hero, style: .continuous)
                    .strokeBorder(Color.appDivider, lineWidth: 0.8)
            }
            .amShadow(AM.Shadow.heroIdle)
        }
        // `play()` triggers the haptic so the style stays silent (no double haptic).
        .buttonStyle(PressableButtonStyle(scale: 0.985, dim: 0.88, haptic: nil))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
        .accessibilityValue(subtitle)
        .accessibilityHint(song == nil ? String(localized: "Featured artwork.") : String(localized: "Plays this song."))
    }

    @ViewBuilder
    private var heroArtwork: some View {
        if let song {
            RemoteArtworkImage(
                url: song.imageURL,
                cornerRadius: 0,
                contentMode: .fill,
                lowResURL: song.thumbnailURL
            )
            .allowsHitTesting(false)
        } else if let playlist {
            PlaylistArtwork(playlist: playlist, cornerRadius: 0)
                .allowsHitTesting(false)
        } else {
            MusicArtworkPlaceholder(cornerRadius: 0)
                .allowsHitTesting(false)
        }
    }

    private func play() {
        if let song {
            AppHaptic.selection.play()
            AudioPlayerManager.shared.play(song: song, context: context.isEmpty ? [song] : context)
        }
    }
}

/// A module's heading. It used to carry a second line ("Fast actions",
/// "Updated for large screens") that described the layout rather than the
/// content, which is a note for us and not for the person using it.
private struct WideHeroModuleTitle: View {
    let title: String

    var body: some View {
        Text(verbatim: title)
            .font(AM.Font.groupHeader)
            .foregroundStyle(.primary)
            .padding(.bottom, 2)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct WideHeroSongRow: View {
    let song: Song
    let context: [Song]
    let label: String

    var body: some View {
        WideHeroActionRow(systemImage: "play.fill", title: label, subtitle: song.title) {
            AppHaptic.selection.play()
            AudioPlayerManager.shared.play(song: song, context: context.isEmpty ? [song] : context)
        }
    }
}

private struct WideHeroActionRow: View {
    let systemImage: String
    let title: String
    let subtitle: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            WideHeroActionRowContent(systemImage: systemImage, title: title, subtitle: subtitle)
        }
        // Callers trigger the haptic inside `action`, so keep the style silent.
        .buttonStyle(PressableButtonStyle(scale: 0.98, dim: 0.78, haptic: nil))
    }
}

private struct WideHeroActionRowContent: View {
    let systemImage: String
    let title: String
    let subtitle: String
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: AM.Spacing.m) {
            ZStack {
                RoundedRectangle(cornerRadius: AM.Radius.thumb, style: .continuous)
                    .fill(Color.appControlInactiveFill)
                Image(systemName: systemImage)
                    .font(.subheadline.bold())
                    .foregroundStyle(Color.appAccent)
            }
            .frame(width: 44, height: 44)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: title)
                    .font(AM.Font.rowTitle.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                Text(verbatim: subtitle)
                    .font(AM.Font.rowSubtitle)
                    .foregroundStyle(.secondary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(AM.Font.chevron)
                .foregroundStyle(.tertiary)
                .frame(width: 44, height: 44)
                .accessibilityHidden(true)
        }
        .padding(AM.Spacing.m)
        .background(Color.appSecondaryBackground, in: RoundedRectangle(cornerRadius: AM.Radius.card, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: AM.Radius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

#Preview("Wide Home Hero") {
    NavigationStack {
        WideHomeHero(
            song: UIPreviewFixtures.sampleSong,
            context: UIPreviewFixtures.sampleSongs,
            latestRelease: (song: UIPreviewFixtures.secondarySong, context: UIPreviewFixtures.sampleSongs),
            playlist: UIPreviewFixtures.samplePlaylist,
            shuffleMix: .madeForYou(UIPreviewFixtures.sampleSongs)
        )
        .padding(AM.Spacing.xl)
        .musicScreenBackground()
    }
}

#Preview("Wide New Hero") {
    NavigationStack {
        WideNewHero(
            primary: UIPreviewFixtures.sampleSong,
            trending: UIPreviewFixtures.sampleSongs,
            context: UIPreviewFixtures.sampleSongs,
            playlist: UIPreviewFixtures.samplePlaylist
        )
        .padding(AM.Spacing.xl)
        .musicScreenBackground()
    }
}
