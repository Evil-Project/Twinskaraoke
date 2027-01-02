import Foundation

/// When each soundbite starts and where its bubble shows: one at a time at
/// first, then faster and faster, so that several talk at once.
nonisolated struct RecapSoundbiteSchedule: Equatable, Sendable {
    struct Entry: Equatable, Sendable {
        let line: Int
        /// One of the eight places on the card.
        let place: Int
        let start: TimeInterval
        /// When its bubble goes, unless another one takes the place first.
        let end: TimeInterval
    }

    static let placeCount = 8
    let entries: [Entry]

    init(seconds: [Double]) {
        var entries: [Entry] = []
        var free = [Double](repeating: 0, count: Self.placeCount)
        var start = 0.2
        for (line, length) in seconds.enumerated() {
            let open = free.indices.filter { free[$0] <= start + 0.001 }
            let place = open.isEmpty ? line % Self.placeCount : open[line * 5 % open.count]
            let end = start + max(1.3, length)
            free[place] = end
            entries.append(Entry(line: line, place: place, start: start, end: end))
            start += max(0.42, 1 - Double(line + 1) * 0.05)
        }
        self.entries = entries
    }

    /// What every place shows at `time`.
    func visible(at time: TimeInterval) -> [Entry] {
        var places = [Int: Entry]()
        for entry in entries where entry.start <= time { places[entry.place] = entry }
        return places.values.filter { $0.end > time }.sorted { $0.place < $1.place }
    }

    /// The soundbites that start after `from` and up to `to`.
    func starting(after from: TimeInterval, upTo to: TimeInterval) -> [Int] {
        entries.filter { $0.start > from && $0.start <= to }.map(\.line)
    }
}
