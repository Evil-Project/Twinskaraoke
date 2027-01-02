import SwiftUI

struct RecapTopFiveSlide: View {
    let songs: [KaraokeRecap.TopSong]

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top, .bottom)
            RecapFittedText(text: title, size: 37, lineHeight: 1.2, isDisplay: true)
                .foregroundStyle(RecapPalette.pink)
                .frame(width: 368, alignment: .leading)
                .recapPlaced(.topLeading, x: 32, y: 96)
                .recapRise()
            VStack(spacing: 6) {
                ForEach(songs.prefix(5).enumerated(), id: \.element.songId) { index, song in
                    RecapTopFiveRow(rank: index + 1, song: song)
                        .recapRise([0, 0.25, 0.25, 0.5, 0.8][index])
                }
            }
            .frame(width: 368)
            .recapPlaced(.topLeading, x: 32, y: 150)
            RecapRunners()
        }
    }

    private var title: String {
        songs.count >= 5 ? String(localized: "Your top five covers") : String(localized: "Your top covers")
    }
}

private struct RecapTopFiveRow: View {
    let rank: Int
    let song: KaraokeRecap.TopSong

    private var unit: String {
        song.plays == 1
            ? String(localized: "play", comment: "Karaoke Recap: a noun, the unit under the number 1.")
            : String(localized: "plays", comment: "Karaoke Recap: a noun, the unit under a number of plays.")
    }

    var body: some View {
        HStack(spacing: 14) {
            RecapOutlinedText(text: String(rank), size: 44, lineWidth: 1.5)
                .frame(width: 34, alignment: .leading)
            RecapCover(song: song, size: CGSize(width: 78, height: 78))
                .overlay { Rectangle().strokeBorder(RecapPalette.pink, lineWidth: 2.5) }
            VStack(alignment: .leading, spacing: 2) {
                RecapText(text: song.title, size: 21, lineHeight: 1.2).lineLimit(1)
                if let artist = song.artist, !artist.isEmpty {
                    RecapText(text: artist, size: 16).lineLimit(1)
                }
                RecapText(text: String(localized: "Covered by \(song.coverArtist)"), size: 16)
                    .foregroundStyle(RecapPalette.control)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 0) {
                RecapText(text: song.plays.formatted(), size: 24, lineHeight: 1.1)
                    .foregroundStyle(RecapPalette.pink)
                RecapText(text: unit, size: 16)
            }
            .fixedSize()
        }
        .foregroundStyle(RecapPalette.plum)
        .frame(height: 86)
        .accessibilityElement(children: .combine)
    }
}
