import Foundation

/// Decides when one quote is over, from what its video does.
nonisolated struct RecapQuoteProgress: Equatable, Sendable {
    enum Step: Equatable, Sendable {
        case wait
        /// The quote has been said; hold the last frame.
        case hold
        case next
    }

    /// Some videos run on after the quote.
    let length: TimeInterval
    private var position = 0.0
    private var held = 0.0
    private var stuck = 0.0

    init(length: TimeInterval) { self.length = length }

    /// `time` seconds passed since the last call, while not paused.
    mutating func advance(by time: TimeInterval, position now: TimeInterval, hasEnded: Bool, hasFailed: Bool) -> Step {
        stuck = now == position ? stuck + time : 0
        position = now
        if hasEnded || now >= length {
            held += time
            return held >= 0.799 ? .next : .hold
        }
        // A video that fails or gets stuck still leaves time to read the quote.
        return stuck >= (hasFailed ? 4.999 : 9.999) ? .next : .wait
    }
}
