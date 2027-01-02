import CoreGraphics
import Foundation

/// One dancer strip: a single row of equal frames.
struct RecapDancer: Equatable {
    let name: String
    let frameCount: Int
    /// The size of a frame at scale 1, on the 432 × 768 card.
    let size: CGSize
    let frameDuration: TimeInterval

    private init(_ name: String, _ frames: Int, _ width: CGFloat, _ height: CGFloat, _ milliseconds: Double = 160) {
        self.name = name
        frameCount = frames
        size = CGSize(width: width, height: height)
        frameDuration = milliseconds / 1000
    }

    static let all: [String: RecapDancer] = Dictionary(uniqueKeysWithValues: [
        RecapDancer("neuro-dance1", 6, 106, 118),
        RecapDancer("neuro-dance2", 12, 104, 121),
        RecapDancer("neuro-dance3", 12, 95, 117),
        RecapDancer("neuro-sing", 9, 105, 119),
        RecapDancer("neuro-sit", 6, 77, 110, 200),
        RecapDancer("neuro-run", 4, 99, 113, 120),
        RecapDancer("neuro-sleep", 2, 109, 63, 960),
        RecapDancer("neuro-pat-evil", 4, 138, 114),
        RecapDancer("evil-dance1", 6, 120, 115),
        RecapDancer("evil-dance2", 8, 105, 118),
        RecapDancer("evil-dance3", 8, 98, 113),
        RecapDancer("evil-dance4", 20, 188, 122),
        RecapDancer("evil-dance5", 9, 99, 116),
        RecapDancer("evil-sing", 9, 106, 118),
        RecapDancer("evil-sit", 6, 98, 101, 200),
        RecapDancer("evil-run", 4, 121, 112, 120),
        RecapDancer("duo-dance", 34, 183, 117),
        RecapDancer("neuro-wink-loop", 10, 114, 118),
        RecapDancer("neuro-listen", 12, 79, 89, 200),
        RecapDancer("neuro-melee", 10, 168, 115, 120),
        RecapDancer("neuro-idle-loop", 39, 107, 117, 170),
        RecapDancer("neuro-jet", 4, 403, 198, 90),
        RecapDancer("evil-listen", 12, 86, 88, 200),
        RecapDancer("evil-melee", 14, 191, 117, 110),
        RecapDancer("evil-idle", 19, 154, 117),
        RecapDancer("evil-jet", 4, 422, 135, 90),
        RecapDancer("bomb-evil", 3, 56, 126, 120),
        RecapDancer("explosion", 19, 300, 158, 47),
    ].map { ($0.name, $0) })

    static let duo = "duo-dance"

    /// The share card's dancers: usually one each, sometimes the pair.
    static func finale() -> [String] {
        if Int.random(in: 0 ..< 6) == 0 { return [duo] }
        return [
            ["neuro-dance1", "neuro-dance2", "neuro-dance3", "neuro-sing"].randomElement(),
            ["evil-dance1", "evil-dance2", "evil-dance3", "evil-dance4", "evil-sing"].randomElement(),
        ].compactMap(\.self)
    }
}
