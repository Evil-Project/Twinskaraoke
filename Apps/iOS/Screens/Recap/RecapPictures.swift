import SDWebImageSwiftUI
import SwiftUI

struct RecapAvatar: View {
    let url: String?
    let size: CGFloat
    var lineWidth: CGFloat = 2.5

    var body: some View {
        WebImage(url: url.flatMap(URL.init(string:)), options: ImageCacheConfig.defaultOptions) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            ZStack {
                RecapPalette.blush
                Image(systemName: "person.fill")
                    .font(.system(size: size * 0.45))
                    .foregroundStyle(RecapPalette.pink)
            }
        }
        .frame(width: size, height: size)
        .clipShape(.circle)
        .overlay { Circle().strokeBorder(RecapPalette.pink, lineWidth: lineWidth) }
        .accessibilityHidden(true)
    }
}

struct RecapCover: View {
    let song: KaraokeRecap.TopSong
    let size: CGSize

    var body: some View {
        WebImage(url: url, options: ImageCacheConfig.defaultOptions) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            if let image = RecapArt.defaultCover(for: song.coverArtist) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                RecapPalette.window
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .accessibilityHidden(true)
    }

    private var url: URL? {
        guard let path = song.imageUrl, let url = URL(string: path) else { return nil }
        return ArtworkURLBuilder.variantURL(from: url, variant: .card)
    }
}

/// A cover in a little retro window.
struct RecapWindow: View {
    let song: KaraokeRecap.TopSong
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 5) {
                Spacer(minLength: 0)
                Rectangle().fill(RecapPalette.pink).frame(width: 6, height: 6)
                Rectangle().fill(RecapPalette.pink).frame(width: 6, height: 6)
            }
            .padding(.horizontal, 6)
            .frame(height: 14)
            RecapCover(song: song, size: CGSize(width: width - 5, height: height))
        }
        .padding(2.5)
        .background(RecapPalette.window)
        .overlay { Rectangle().strokeBorder(RecapPalette.pink, lineWidth: 2.5) }
        .frame(width: width)
        .accessibilityHidden(true)
    }
}

struct RecapLogo: View {
    let width: CGFloat

    var body: some View {
        if let image = RecapArt.image("logo") {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(width: width)
                .accessibilityLabel(Text(verbatim: "Neuro & Evil Karaoke Recap"))
        }
    }
}
