import UIKit

/// The recap's bundled pictures, decoded once and kept while the app needs
/// them.
@MainActor
enum RecapArt {
    private static let pictures = NSCache<NSString, UIImage>()
    private static let strips = NSCache<NSString, RecapFrames>()

    static func image(_ name: String, type: String = "webp") -> UIImage? {
        if let cached = pictures.object(forKey: name as NSString) { return cached }
        guard let url = Bundle.main.url(forResource: "recap-\(name)", withExtension: type),
              let image = UIImage(contentsOfFile: url.path)
        else { return nil }
        pictures.setObject(image, forKey: name as NSString)
        return image
    }

    /// A dancer's strip cut into frames. Some strips are over 9,000 pixels
    /// wide, more than some devices draw in one piece.
    static func frames(of dancer: RecapDancer) async -> [UIImage] {
        let key = dancer.name as NSString
        if let cached = strips.object(forKey: key) { return cached.images }
        // Decoded once up front: a frame cut from an undecoded strip would
        // decode the whole strip again every time it is drawn.
        guard let strip = await image(dancer.name)?.byPreparingForDisplay()?.cgImage else { return [] }
        let width = strip.width / dancer.frameCount
        let images = (0 ..< dancer.frameCount).compactMap { index in
            strip.cropping(to: CGRect(x: index * width, y: 0, width: width, height: strip.height)).map { UIImage(cgImage: $0) }
        }
        strips.setObject(RecapFrames(images: images), forKey: key)
        return images
    }

    static func defaultCover(for coverArtist: String) -> UIImage? {
        let name = coverArtist == "Neuro & Evil" ? "duet" : coverArtist.localizedStandardContains("neuro") ? "neuro" : "evil"
        return image("cover-\(name)", type: "png")
    }
}

/// `NSCache` holds objects, not arrays.
private final class RecapFrames {
    let images: [UIImage]
    init(images: [UIImage]) { self.images = images }
}
