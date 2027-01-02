import SwiftUI

/// The colours of the bars and buttons over a slide.
enum RecapChromeStyle {
    case plain, intro, night, finale

    var tint: Color {
        self == .night || self == .finale ? .white : RecapPalette.control
    }

    var track: Color {
        switch self {
        case .night: .white.opacity(0.3)
        case .finale: RecapPalette.plum.opacity(0.45)
        case .plain, .intro: RecapPalette.control.opacity(0.22)
        }
    }

    /// Keeps the buttons readable over moving or detailed pictures.
    var backing: Color {
        switch self {
        case .intro: RecapPalette.introPaper
        case .finale: RecapPalette.control
        case .plain, .night: .clear
        }
    }
}
