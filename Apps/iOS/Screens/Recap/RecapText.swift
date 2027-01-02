import SwiftUI

/// A line or paragraph in the recap's typeface.
struct RecapText: View {
    let text: String
    let size: CGFloat
    /// Line height as a multiple of the size, as in the website's CSS.
    var lineHeight: CGFloat = 1.25
    /// First Coffee's comma looks like a full stop at reading sizes, and its
    /// underscore like a dash, so everything but the big titles draws both in
    /// the backup font.
    var isDisplay = false
    /// Names to show in the recap's pink.
    var names: [String] = []

    var body: some View {
        Text(attributed)
            .lineHeight(.exact(points: size * lineHeight))
    }

    private var attributed: AttributedString {
        var string = AttributedString(text)
        string.font = Font(RecapFont.ctFont(size: size))
        for name in names {
            if let range = string.range(of: name) { string[range].foregroundColor = RecapPalette.pink }
        }
        guard !isDisplay else { return string }
        var index = string.startIndex
        while index < string.endIndex {
            let next = string.index(afterCharacter: index)
            if [",", "_"].contains(string.characters[index]) { string[index ..< next].font = Font(RecapFont.backup(size: size)) }
            index = next
        }
        return string
    }
}
