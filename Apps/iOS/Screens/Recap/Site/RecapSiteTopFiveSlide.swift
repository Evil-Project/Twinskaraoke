import SwiftUI

struct RecapSiteTopFiveSlide: View {
    let songs: [KaraokeSiteRecap.TopSong]

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top, .bottom)
            RecapFittedText(text: String(localized: "Top five covers"), size: 37, lineHeight: 1.2, isDisplay: true)
                .foregroundStyle(RecapPalette.pink)
                .frame(width: 368, alignment: .leading)
                .recapPlaced(.topLeading, x: 32, y: 94)
                .recapRise()
            VStack(spacing: 6) {
                ForEach(songs.prefix(5).enumerated(), id: \.offset) { index, song in
                    row(song, rank: index + 1).recapRise([0, 0.25, 0.25, 0.5, 0.8][index])
                }
            }
            .frame(width: 368)
            .recapPlaced(.topLeading, x: 32, y: 146)
            RecapRunners()
        }
    }

    private func row(_ song: KaraokeSiteRecap.TopSong, rank: Int) -> some View {
        HStack(spacing: 12) {
            RecapOutlinedText(text: String(rank), size: 44, lineWidth: 1.5).frame(width: 32, alignment: .leading)
            RecapRemotePicture(url: song.imageUrl)
                .frame(width: 78, height: 78)
                .overlay { Rectangle().strokeBorder(RecapPalette.pink, lineWidth: 2.5) }
            VStack(alignment: .leading, spacing: 2) {
                RecapText(text: song.title, size: 19, lineHeight: 1.15).lineLimit(2)
                if let artist = song.artist, !artist.isEmpty { RecapText(text: artist, size: 16).lineLimit(1) }
                RecapText(text: song.coverArtist, size: 16).foregroundStyle(RecapPalette.control).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 0) {
                RecapText(text: song.plays.formatted(), size: 22, lineHeight: 1.1).foregroundStyle(RecapPalette.pink)
                RecapText(text: String(localized: "plays", comment: "Karaoke Recap: a noun, the unit under a number of plays."), size: 16)
            }
            .fixedSize()
        }
        .foregroundStyle(RecapPalette.plum)
        .frame(height: 88)
        .accessibilityElement(children: .combine)
    }
}
