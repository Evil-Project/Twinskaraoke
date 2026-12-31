import SwiftUI

/// How a day in the recap's calendar is drawn, in the calendar and its key.
extension RecapStory.DayMark {
    var color: Color {
        switch self {
        case .none: RecapPalette.emptyDay
        case .active: RecapPalette.rose
        case .neuro: RecapPalette.neuro
        case .evil: RecapPalette.evil
        case .both: RecapPalette.both
        }
    }

    /// Fills `box`. With `showsPattern`, each singer also has a sign of their
    /// own: a dot for Neuro, a slash for Evil and a cross for both.
    func draw(in box: CGRect, showsPattern: Bool, context: GraphicsContext) {
        context.fill(Path(box), with: .color(color))
        guard showsPattern else { return }
        let inner = box.insetBy(dx: box.width * 0.2, dy: box.height * 0.3)
        var sign = Path()
        switch self {
        case .none, .active:
            return
        case .neuro:
            let side = min(inner.width, inner.height)
            let dot = CGRect(x: box.midX - side / 2, y: box.midY - side / 2, width: side, height: side)
            context.fill(Path(ellipseIn: dot), with: .color(.white))
            return
        case .evil, .both:
            sign.move(to: CGPoint(x: inner.minX, y: inner.maxY))
            sign.addLine(to: CGPoint(x: inner.maxX, y: inner.minY))
            if self == .both {
                sign.move(to: CGPoint(x: inner.minX, y: inner.minY))
                sign.addLine(to: CGPoint(x: inner.maxX, y: inner.maxY))
            }
        }
        context.stroke(sign, with: .color(.white), lineWidth: 2)
    }
}
