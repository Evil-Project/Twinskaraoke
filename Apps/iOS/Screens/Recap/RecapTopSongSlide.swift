import SwiftUI

struct RecapTopSongSlide: View {
    let songs: [KaraokeRecap.TopSong]
    @Environment(\.locale) private var locale

    var body: some View {
        if let top = songs.first {
            ZStack {
                RecapPaper()
                RecapLines(.top, .blue, .middle)
                RecapFittedText(text: String(localized: "Your most\nplayed cover"), size: 24)
                    .foregroundStyle(RecapPalette.plum)
                    // Up to the dancer on the cover below.
                    .frame(maxWidth: 165, alignment: .leading)
                    .recapPlaced(.topLeading, x: 32, y: 96)
                    .recapRise()
                if songs.indices.contains(2) {
                    RecapWindow(song: songs[2], width: 104, height: 84)
                        .recapPlaced(.topTrailing, x: 18, y: 146)
                        .recapRise(0.5)
                }
                if songs.indices.contains(4) {
                    RecapWindow(song: songs[4], width: 96, height: 70)
                        .recapPlaced(.topLeading, x: 16, y: 384)
                        .recapRise(0.8)
                }
                RecapWindow(song: top, width: 282, height: 276)
                    .recapPlaced(.topLeading, x: 64, y: 172)
                    .recapRise(0.25)
                dancer(for: RecapSinger(name: top.coverArtist)).recapRise(0.8)
                // The largest title that leaves the logo below it clear.
                ViewThatFits(in: .vertical) {
                    ForEach(titleSizes(for: top.title), id: \.self) { size in
                        details(of: top, titleSize: size)
                    }
                }
                .frame(width: 368, height: 190, alignment: .topLeading)
                .recapPlaced(.topLeading, x: 32, y: 486)
                .recapRise(0.5)
            }
        }
    }

    private func details(of song: KaraokeRecap.TopSong, titleSize: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            RecapText(text: song.title, size: titleSize, lineHeight: 1.2, isDisplay: true)
                .foregroundStyle(RecapPalette.pink)
                .lineLimit(2)
            RecapText(text: credit(of: song), size: 20, lineHeight: 1.4).lineLimit(1)
            VStack(alignment: .leading, spacing: 0) {
                RecapText(text: String(localized: "You played it \(song.plays) times."), size: 20, lineHeight: 1.4)
                RecapText(
                    text: String(localized: "That’s \(RecapDay.text(minutes: song.minutes, locale: locale)) of listening time."),
                    size: 20, lineHeight: 1.4
                )
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)
        }
        .foregroundStyle(RecapPalette.plum)
        .frame(width: 368, alignment: .leading)
    }

    /// Left of the close button, which the website keeps elsewhere.
    @ViewBuilder private func dancer(for singer: RecapSinger) -> some View {
        switch singer {
        case .neuro: RecapSprite(name: "neuro-dance3", scale: 0.9).recapPlaced(.bottomLeading, x: 202, y: 595)
        case .evil: RecapSprite(name: "evil-dance2", scale: 0.9).recapPlaced(.bottomLeading, x: 198, y: 595)
        case .duet: RecapSprite(name: RecapDancer.duo, scale: 0.78).recapPlaced(.bottomLeading, x: 160, y: 595)
        }
    }

    private func titleSizes(for title: String) -> [CGFloat] {
        let largest: CGFloat = switch title.count {
        case ...8: 72
        case ...14: 54
        case ...22: 38
        default: 28
        }
        return Array(stride(from: largest, through: 20, by: -4))
    }

    private func credit(of song: KaraokeRecap.TopSong) -> String {
        guard let artist = song.artist, !artist.isEmpty else {
            return String(localized: "Covered by \(song.coverArtist)")
        }
        return String(localized: "\(artist), covered by \(song.coverArtist)",
                      comment: "Karaoke Recap: the original artist, then who sings the cover.")
    }
}
