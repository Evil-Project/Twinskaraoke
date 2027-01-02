import SDWebImageSwiftUI
import SwiftUI

/// The logos of the three sites.
struct RecapSiteLogos: View {
    let size: CGFloat
    let spacing: CGFloat

    static let names = ["neuro", "evil", "twins"]

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(Self.names, id: \.self) { name in
                RecapSitePicture(name: "site-logo-\(name)").frame(width: size, height: size)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: "NeuroKaraoke, EvilKaraoke, TwinsKaraoke"))
        .accessibilityAddTraits(.isImage)
    }
}

/// One of the recap's bundled pictures.
struct RecapSitePicture: View {
    let name: String
    var type = "webp"

    var body: some View {
        if let image = RecapArt.image(name, type: type) {
            Image(uiImage: image).resizable().scaledToFit()
        }
    }
}

/// A picture from the website, filling its frame.
struct RecapRemotePicture: View {
    let url: String?

    var body: some View {
        Color.clear
            .overlay {
                WebImage(url: url.flatMap(URL.init(string:)), options: ImageCacheConfig.defaultOptions) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    RecapPalette.podiumDuet
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }
}

/// A heading with a line below it, as on most of the later slides.
struct RecapSiteTitle: View {
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RecapFittedText(text: title, size: 38, lineHeight: 1.1)
                .foregroundStyle(RecapPalette.pink)
                .recapRise()
            RecapFittedText(text: text, size: 18, lineHeight: 1.4)
                .foregroundStyle(RecapPalette.plum)
                .recapRise(0.25)
        }
        .frame(width: 368, alignment: .leading)
        .recapPlaced(.topLeading, x: 32, y: 86)
    }
}

/// Thanks someone at the foot of a slide, with their picture.
struct RecapSiteCredit: View {
    struct Face: Identifiable {
        let id: String
        let url: String?
    }

    let faces: [Face]
    let text: String
    let names: [String]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(faces) { RecapFace(letter: $0.id.prefix(1).uppercased(), url: $0.url) }
            RecapText(text: text, size: 16, names: names)
                .foregroundStyle(RecapPalette.plum)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 8)
        }
        .frame(width: 368, height: 52, alignment: .leading)
        .recapPlaced(.topLeading, x: 32, y: 616)
        .recapRise(0.5)
    }
}

/// The letter shows when someone has no picture, or theirs no longer loads.
private struct RecapFace: View {
    let letter: String
    let url: String?

    var body: some View {
        WebImage(url: url.flatMap(URL.init(string:)), options: ImageCacheConfig.defaultOptions) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            RecapPalette.podiumDuet.overlay {
                RecapText(text: letter, size: 22).foregroundStyle(RecapPalette.pink)
            }
        }
        .frame(width: 46, height: 46)
        .clipShape(.circle)
        .overlay { Circle().strokeBorder(RecapPalette.pink, lineWidth: 2.5) }
        .accessibilityHidden(true)
    }
}

/// A ranking as bars, the longest one in pink.
struct RecapSiteBars: View {
    struct Row {
        let name: String
        let value: Int
        let label: String
    }

    let title: String
    let rows: [Row]

    var body: some View {
        ZStack {
            RecapFittedText(text: title, size: 20, lineHeight: 1.4)
                .foregroundStyle(RecapPalette.plum)
                .frame(width: 368, alignment: .leading)
                .recapPlaced(.topLeading, x: 32, y: 292)
                .recapRise(0.25)
            VStack(spacing: 9) {
                ForEach(rows.enumerated(), id: \.offset) { index, row in
                    HStack(spacing: 0) {
                        RecapFittedText(text: row.name, size: 17).frame(width: 138, alignment: .leading)
                        Rectangle()
                            .fill(index == 0 ? RecapPalette.pink : RecapPalette.rose)
                            .frame(width: max(4, 166 * Double(row.value) / Double(most)), height: 22)
                        Spacer(minLength: 4)
                        RecapText(text: row.label, size: 17).fixedSize()
                    }
                    .frame(height: 26)
                    .accessibilityElement(children: .combine)
                }
            }
            .foregroundStyle(RecapPalette.plum)
            .frame(width: 368)
            .recapPlaced(.topLeading, x: 32, y: 332)
            .recapRise(0.5)
        }
    }

    private var most: Int { max(1, rows.map(\.value).max() ?? 1) }
}

/// A number in the recap's pink above what it counts.
struct RecapSiteBigTitle: View {
    let title: String
    let text: String
    /// Keeps clear of the dancer on the right.
    var width: CGFloat = 250

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            RecapFittedText(text: title, size: 58, lineHeight: 1.04, isDisplay: true)
                .foregroundStyle(RecapPalette.pink)
                .frame(width: width, height: 121, alignment: .topLeading)
                .recapRise()
            RecapFittedText(text: text, size: 20, lineHeight: 1.4)
                .foregroundStyle(RecapPalette.plum)
                .recapRise(0.25)
        }
        .frame(width: 368, alignment: .leading)
        .recapPlaced(.topLeading, x: 32, y: 92)
    }
}

enum RecapNumber {
    /// "3.4M", "337万": short in every language.
    static func short(_ value: Int) -> String {
        value.formatted(.number.notation(.compactName).precision(.fractionLength(0 ... 1)))
    }

    static func percent(_ value: Int) -> String {
        (Double(value) / 100).formatted(.percent.precision(.fractionLength(0)))
    }

    static func whole(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0)))
    }
}
