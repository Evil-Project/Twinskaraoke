import Foundation

/// Where each badge hangs on the recap's wall: rows of pins that take turns
/// being one shorter, as big as they can be. Measured on the 432 × 768 card.
nonisolated struct RecapBadgeWall: Equatable, Sendable {
    struct Place: Equatable, Sendable {
        let x: Double
        let y: Double
        let degrees: Double
        /// 1, 2 or 3: the third of the wall it belongs to, from the top.
        let part: Int
    }

    /// The side of every badge.
    let size: Double
    let places: [Place]

    private static let left = 24.0, top = 254.0, width = 384.0, height = 418.0
    private static let turns = [-6.0, 4, -3, 7, -5, 3, 5]

    init(count: Int) {
        guard count > 0 else {
            size = 0
            places = []
            return
        }
        var columns = 3
        while true {
            let size = Self.width / Double(columns), rowStep = size * 0.87
            var rows: [Int] = []
            var placed = 0
            while placed < count {
                let row = min(count - placed, columns - rows.count % 2)
                rows.append(row)
                placed += row
            }
            let used = size + Double(rows.count - 1) * rowStep
            guard used <= Self.height else {
                columns += 1
                continue
            }
            var places: [Place] = []
            for (row, length) in rows.enumerated() {
                // The last row may be shorter, so it sits near the middle.
                let skip = (columns - row % 2 - length) / 2
                let depth = Double(row) / Double(rows.count)
                for column in 0 ..< length {
                    places.append(Place(
                        x: Self.left + (Double(column + skip) + Double(row % 2) * 0.5) * size,
                        y: Self.top + (Self.height - used) / 2 + Double(row) * rowStep,
                        degrees: Self.turns[places.count % Self.turns.count],
                        part: depth < 1.0 / 3 ? 1 : depth < 2.0 / 3 ? 2 : 3
                    ))
                }
            }
            self.size = size
            self.places = places
            return
        }
    }
}
