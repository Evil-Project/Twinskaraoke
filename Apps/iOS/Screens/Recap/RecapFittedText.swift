import SwiftUI

/// Recap text at the largest size that fits the width it is offered, for
/// titles and labels that are longer in some languages.
///
/// `minimumScaleFactor` can't do this: it measures the text smaller but keeps
/// drawing the recap's Core Text font at full size, which cuts it off.
struct RecapFittedText: View {
    let text: String
    let size: CGFloat
    var lineHeight: CGFloat = 1.25
    var isDisplay = false

    private static let scales: [CGFloat] = [1, 0.9, 0.8, 0.7, 0.6, 0.5, 0.4]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            ForEach(Self.scales, id: \.self) { scale in
                RecapText(text: text, size: size * scale, lineHeight: lineHeight, isDisplay: isDisplay)
                    // Its own size or none: a candidate that is offered less
                    // would cut its last line off instead of making way.
                    .fixedSize()
            }
        }
    }
}
