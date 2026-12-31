import CoreText
import SwiftUI
import UIKit

/// First Coffee, the recap's typeface, with Chalkboard SE for what it lacks
/// and the system's own fonts for other scripts.
///
/// Sizes are fixed: the recap is a 432 × 768 card scaled to the screen, not
/// text that reflows. VoiceOver reads every slide.
enum RecapFont {
    private static let descriptor: CTFontDescriptor? = {
        guard let url = Bundle.main.url(forResource: "recap-first-coffee", withExtension: "ttf"),
              let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
              let descriptor = descriptors.first
        else { return nil }
        let backup = CTFontDescriptorCreateWithNameAndSize("ChalkboardSE-Bold" as CFString, 0)
        return CTFontDescriptorCreateCopyWithAttributes(
            descriptor, [kCTFontCascadeListAttribute: [backup]] as CFDictionary
        )
    }()

    static func ctFont(size: CGFloat) -> CTFont {
        guard let descriptor else { return backup(size: size) }
        return CTFontCreateWithFontDescriptor(descriptor, size, nil)
    }

    static func backup(size: CGFloat) -> CTFont {
        CTFontCreateWithName("ChalkboardSE-Bold" as CFString, size, nil)
    }
}
