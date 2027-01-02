import Foundation

/// The artworks slide: three rings of cards that turn once in eleven seconds,
/// the middle one the other way. A card at the back, where nobody sees it,
/// becomes the next artist's, so every artist comes to the front once.
nonisolated struct RecapArtworkWall: Equatable, Sendable {
    static let ringCount = 3
    static let cardCount = 14
    static let turnDuration: TimeInterval = 11
    /// How long a card takes to move up one place.
    static let stepDuration = turnDuration / Double(cardCount)

    /// The artwork on every card, by ring and place.
    private(set) var cards: [[Int]]
    private(set) var step = 0
    private var queue: [Int]

    init(artworkCount: Int) {
        guard artworkCount > 0 else {
            cards = []
            queue = []
            return
        }
        cards = (0 ..< Self.ringCount).map { ring in
            (0 ..< Self.cardCount).map { (ring * Self.cardCount + $0) % artworkCount }
        }
        queue = Array((0 ..< artworkCount).dropFirst(Self.ringCount * Self.cardCount))
    }

    /// The artworks that come next, to load ahead.
    var upcoming: ArraySlice<Int> { queue.prefix(12) }

    /// Moves every ring up one place and changes the cards now at the back.
    mutating func advance() {
        guard !cards.isEmpty else { return }
        step += 1
        for ring in cards.indices {
            let card = Self.place(halfWay: true, ring: ring, step: step)
            // The first six of each ring go behind before they have been in
            // front, so they soon get another turn.
            if step <= 6 { queue.insert(cards[ring][card], at: min(9, queue.count)) }
            if !queue.isEmpty { cards[ring][card] = queue.removeFirst() }
        }
    }

    /// The card at the front or at the back of a ring after `step` moves.
    static func place(halfWay: Bool, ring: Int, step: Int) -> Int {
        let start = halfWay ? cardCount / 2 : 0
        let moved = ring == 1 ? start + step : start - step
        return ((moved % cardCount) + cardCount) % cardCount
    }

    struct Pose: Equatable, Sendable {
        /// Across from the middle of the card.
        let x: Double
        let scale: Double
        let opacity: Double
    }

    /// Where a card is after `elapsed` seconds, seen from 1,400 points away.
    static func pose(ring: Int, card: Int, elapsed: TimeInterval) -> Pose {
        let direction = ring == 1 ? -1.0 : 1
        let turns = Double(card) / Double(cardCount) + direction * elapsed / turnDuration
        let part = turns - turns.rounded(.down) // 0 is the front, 0.5 the back
        let angle = part * 2 * .pi
        let scale = 1400 / (1400 - 232 * cos(angle))
        let distance = min(part, 1 - part)
        return Pose(x: 232 * sin(angle) * scale, scale: scale, opacity: min(1, max(0, (0.25 - distance) / 0.04)))
    }
}
