import SwiftUI

struct RecapSitePlaylistsSlide: View {
    let recap: KaraokeSiteRecap

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top)
            RecapSiteTitle(
                title: String(localized: "\(recap.playlistCount.formatted()) playlists", comment: "A large number of playlists."),
                text: String(
                    localized: "with \(recap.playlistSongCount.formatted()) songs added to them.",
                    comment: "Karaoke Recap: follows “2,902 playlists”."
                )
            )
            if let top = recap.topPlaylist { topPlaylist(top) }
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(69), spacing: 5.75), count: 5), spacing: 6) {
                ForEach(recap.playlistCovers.prefix(10).enumerated(), id: \.offset) { _, url in
                    RecapRemotePicture(url: url)
                        .frame(width: 69, height: 69)
                        .overlay { Rectangle().strokeBorder(RecapPalette.pink, lineWidth: 2.5) }
                }
            }
            .frame(width: 368)
            .recapPlaced(.topLeading, x: 32, y: 372)
            .recapRise(0.5)
            VStack(spacing: 0) {
                fact(recap.privatePlaylistCount, String(
                    localized: "are private playlists.",
                    comment: "Karaoke Recap: a large number comes before it."
                )).recapRise(0.5)
                if let favorite = recap.playlistFavorite {
                    fact(favorite.count, String(
                        localized: "have \(favorite.name) in them, more than any other cover.",
                        comment: "Karaoke Recap: a number of playlists comes before it. The placeholder is a song title."
                    ))
                    .recapRise(0.8)
                }
            }
            .frame(width: 368)
            .recapPlaced(.topLeading, x: 32, y: 540)
        }
    }

    private func topPlaylist(_ playlist: KaraokeSiteRecap.Playlist) -> some View {
        ZStack {
            RecapClock { elapsed in RecapRecord().rotationEffect(.degrees(elapsed / 6 * 360)) }
                .frame(width: 168, height: 168)
                .recapPlaced(.topLeading, x: 110, y: 180)
                .recapRise(0.25)
            RecapRemotePicture(url: playlist.imageUrl)
                .frame(width: 176, height: 176)
                .overlay { Rectangle().strokeBorder(RecapPalette.pink, lineWidth: 3) }
                .recapPlaced(.topLeading, x: 32, y: 176)
                .recapRise(0.25)
            VStack(alignment: .leading, spacing: 4) {
                RecapFittedText(text: playlist.name, size: 29, lineHeight: 1.1).foregroundStyle(RecapPalette.pink)
                RecapText(text: String(
                    localized: "by \(playlist.createdBy)",
                    comment: "Who made a playlist. The placeholder is a username."
                ), size: 16, lineHeight: 1.3)
                RecapText(text: String(
                    localized: "Most played, with \(playlist.plays.formatted()) plays",
                    comment: "Karaoke Recap: about a playlist."
                ), size: 16, lineHeight: 1.3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
            }
            .foregroundStyle(RecapPalette.plum)
            .frame(width: 120, alignment: .leading)
            .recapPlaced(.topLeading, x: 292, y: 190)
            .recapRise(0.5)
            .accessibilityElement(children: .combine)
        }
    }

    private func fact(_ count: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            RecapText(text: count.formatted(), size: 30, lineHeight: 1.1)
                .foregroundStyle(RecapPalette.pink)
                .fixedSize()
                .frame(width: 84, alignment: .leading)
            RecapText(text: text, size: 18, lineHeight: 1.3)
                .foregroundStyle(RecapPalette.plum)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 10)
        .overlay(alignment: .top) { RecapPalette.barMuted.frame(height: 2.5) }
        .accessibilityElement(children: .combine)
    }
}

private struct RecapRecord: View {
    var body: some View {
        ZStack {
            Circle().fill(RecapPalette.videoFrame).padding(1)
            ForEach([74.0, 65, 56, 47, 38], id: \.self) { radius in
                Circle().stroke(RecapPalette.recordGroove, lineWidth: 1.5).frame(width: 2 * radius, height: 2 * radius)
            }
            ForEach([-45.0, 135], id: \.self) { degrees in
                Circle()
                    .trim(from: 0, to: 0.085)
                    .stroke(RecapPalette.recordGroove.opacity(0.45), lineWidth: 80)
                    .frame(width: 80, height: 80)
                    .rotationEffect(.degrees(degrees))
            }
            Circle().fill(RecapPalette.nightPeak).frame(width: 54, height: 54)
            Circle().fill(RecapPalette.podiumNeuro).frame(width: 10, height: 10)
        }
        .accessibilityHidden(true)
    }
}
