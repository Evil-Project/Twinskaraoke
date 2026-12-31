import CoreText
import SwiftUI

/// Filled and outlined numbers. SwiftUI's `Text` has no stroke, so the glyphs
/// are drawn as a shape.
struct RecapOutlinedText: View {
    let text: String
    let size: CGFloat
    let lineWidth: CGFloat
    var tracking: CGFloat = 0

    var body: some View {
        let glyphs = RecapGlyphs(text: text, size: size, tracking: tracking)
        ZStack {
            glyphs.fill(RecapPalette.blush)
            glyphs.stroke(RecapPalette.outline, style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round))
        }
        .frame(width: glyphs.bounds.width, height: glyphs.bounds.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: text))
        .accessibilityAddTraits(.isStaticText)
    }
}

/// The outline of one line of text, trimmed to its glyphs.
private struct RecapGlyphs: Shape {
    let outline: Path
    let bounds: CGRect

    init(text: String, size: CGFloat, tracking: CGFloat) {
        let string = NSAttributedString(string: text, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): RecapFont.ctFont(size: size),
            NSAttributedString.Key(kCTKernAttributeName as String): tracking,
        ])
        let path = CGMutablePath()
        let runs = CTLineGetGlyphRuns(CTLineCreateWithAttributedString(string)) as? [CTRun] ?? []
        for run in runs {
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: count), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: count), &positions)
            let attributes = CTRunGetAttributes(run) as NSDictionary
            // A run in another script has its own font.
            guard let value = attributes[kCTFontAttributeName as String] else { continue }
            let font = value as! CTFont // swiftlint:disable:this force_cast - a CF type under its own key, which `as?` rejects
            for (glyph, position) in zip(glyphs, positions) {
                // Core Text draws upwards from the baseline.
                let transform = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: position.x, ty: 0)
                if let shape = CTFontCreatePathForGlyph(font, glyph, nil) { path.addPath(shape, transform: transform) }
            }
        }
        let box = path.isEmpty ? .zero : path.boundingBoxOfPath
        bounds = CGRect(origin: .zero, size: box.size)
        outline = Path(path).offsetBy(dx: -box.minX, dy: -box.minY)
    }

    nonisolated func path(in rect: CGRect) -> Path {
        outline
    }
}
