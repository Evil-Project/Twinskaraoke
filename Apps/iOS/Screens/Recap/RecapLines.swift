import SwiftUI

/// The coloured circuit lines behind a slide, drawn in from the left. Each
/// picture covers the whole card and a slide shows one band of it.
struct RecapLines: View {
    enum Band: Hashable {
        case top, middle, blue, bottom, pink, blue2

        var picture: String {
            switch self {
            case .top, .middle: "line-purple"
            case .blue, .bottom: "line-blue"
            case .pink: "line-pink"
            case .blue2: "line-blue-2"
            }
        }

        var range: ClosedRange<CGFloat> {
            switch self {
            case .top: 0 ... 120
            case .middle: 300 ... 360
            case .blue: 200 ... 304
            case .bottom: 608 ... 656
            case .pink: 430 ... 510
            case .blue2: 518 ... 540
            }
        }
    }

    let bands: [Band]

    init(_ bands: Band...) { self.bands = bands }

    var body: some View {
        ZStack {
            ForEach(bands.enumerated(), id: \.element) { index, band in
                RecapLine(picture: band.picture, range: band.range, delay: Double(index) * 0.2)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct RecapLine: View {
    let picture: String
    var range: ClosedRange<CGFloat> = 0 ... RecapCard.size.height
    var delay: TimeInterval = 0
    @Environment(\.appReduceMotion) private var reduceMotion
    @State private var isDrawn = false

    var body: some View {
        if let image = RecapArt.image(picture) {
            Image(uiImage: image)
                .resizable()
                .frame(width: RecapCard.size.width, height: RecapCard.size.height)
                .mask(alignment: .topLeading) {
                    Rectangle()
                        .frame(
                            width: isDrawn || reduceMotion ? RecapCard.size.width : 0,
                            height: range.upperBound - range.lowerBound
                        )
                        .offset(y: range.lowerBound)
                }
                .onAppear {
                    withAnimation(AppMotion.easeInOut(duration: 1.5).delay(delay)) { isDrawn = true }
                }
        }
    }
}

struct RecapPaper: View {
    var body: some View {
        if let image = RecapArt.image("background") {
            Image(uiImage: image).resizable().accessibilityHidden(true)
        } else {
            RecapPalette.paper
        }
    }
}
