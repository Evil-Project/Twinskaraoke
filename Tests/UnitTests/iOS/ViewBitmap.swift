import SwiftUI
import UIKit

/// A SwiftUI view drawn into a bitmap, for tests that look at pixels.
///
/// The images `ImageRenderer` returns from `uiImage` and `cgImage` aren't
/// finished: on a machine with a GPU, their pixels are drawn when something
/// first reads them. Reading gives up after a few seconds, which a busy CI
/// runner can need just to prepare the GPU, and the image stays empty.
/// `render(rasterizationScale:renderer:)` draws into a bitmap of our own
/// instead, and the pixels are there when it returns.
@MainActor
struct ViewBitmap {
    enum Failure: Error {
        case noBitmap
        case nothingDrawn
    }

    /// The picture, at the renderer's scale.
    let image: UIImage
    /// Rows from top to bottom, four bytes per pixel: red, green, blue, alpha.
    let pixels: [UInt8]
    /// The size in pixels.
    let width: Int
    let height: Int

    init(_ renderer: ImageRenderer<some View>) throws {
        let scale = renderer.scale
        var bitmap: CGContext?
        renderer.render(rasterizationScale: scale) { size, draw in
            let width = Int((size.width * scale).rounded(.up))
            bitmap = CGContext(
                data: nil, width: width, height: Int((size.height * scale).rounded(.up)),
                bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
            guard let bitmap else { return }
            bitmap.scaleBy(x: scale, y: scale)
            draw(bitmap)
        }
        guard let bitmap, let picture = bitmap.makeImage(), let data = bitmap.data else { throw Failure.noBitmap }
        width = bitmap.width
        height = bitmap.height
        pixels = Array(UnsafeRawBufferPointer(start: data, count: width * height * 4))
        image = UIImage(cgImage: picture, scale: scale, orientation: .up)
        // An empty picture would satisfy a test that looks for stray pixels.
        guard pixels.contains(where: { $0 != 0 }) else { throw Failure.nothingDrawn }
    }

    /// The pixels of the top `rows` rows.
    func top(rows: Int) -> ArraySlice<UInt8> {
        pixels.prefix(rows * width * 4)
    }
}
