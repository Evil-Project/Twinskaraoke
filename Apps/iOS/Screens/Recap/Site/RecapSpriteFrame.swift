import SwiftUI

/// One frame of a strip, chosen by whoever shows it.
struct RecapSpriteFrame: View {
    let name: String
    let index: Int
    @State private var frames: [UIImage] = []

    var body: some View {
        if let strip = RecapDancer.all[name] {
            Color.clear
                .overlay {
                    if frames.indices.contains(index) { Image(uiImage: frames[index]).resizable() }
                }
                .frame(width: strip.size.width, height: strip.size.height)
                .task { frames = await RecapArt.frames(of: strip) }
                .accessibilityHidden(true)
        }
    }
}
