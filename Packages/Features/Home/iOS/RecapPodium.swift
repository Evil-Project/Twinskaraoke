import Foundation

/// One block of the recap's team slide: the top two cover artists, and
/// everyone else together as "Other".
nonisolated struct RecapPodium: Equatable, Sendable, Identifiable {
    enum Kind: Equatable, Sendable { case artist(RecapSinger), other }

    let kind: Kind
    /// Empty for "Other", which the view names.
    let name: String
    let minutes: Int
    let height: Double
    /// The runner-up sits; everyone else dances.
    let sits: Bool
    let dancer: String
    let dancerScale: Double

    var id: String { kind == .other ? "other" : name }
}

nonisolated extension RecapStory {
    /// Everyone below the top two.
    var otherArtists: [KaraokeRecap.CoverArtist] { Array(recap.coverArtists.dropFirst(2)) }

    /// Left to right. Neuro stands on the left and Evil on the right, whoever
    /// wins, with "Other" between them.
    var podiums: [RecapPodium] {
        guard let first = recap.coverArtists.first else { return [] }
        let second = recap.coverArtists.dropFirst().first
        let others = otherArtists.reduce(0) { $0 + $1.minutes }
        let one = RecapSinger(name: first.name)
        let two = second.map { RecapSinger(name: $0.name) } ?? one
        let tallest = Double(max(first.minutes, others, 1))
        func height(_ minutes: Int, atLeast least: Double) -> Double {
            max(least, (288 * Double(minutes) / tallest).rounded(.down))
        }

        func podium(_ artist: KaraokeRecap.CoverArtist, _ singer: RecapSinger, sits: Bool) -> RecapPodium {
            let (dancer, scale): (String, Double) = switch singer {
            case .duet: ("duo-dance", 0.66)
            case .neuro: sits ? ("neuro-sit", 1.15) : ("neuro-dance2", 1.1)
            case .evil: sits ? ("evil-sit", 1.15) : ("evil-dance3", 1.12)
            }
            return RecapPodium(
                kind: .artist(singer), name: artist.name, minutes: artist.minutes,
                height: height(artist.minutes, atLeast: sits ? 130 : 110),
                sits: sits, dancer: dancer, dancerScale: scale
            )
        }

        // Everyone dances when the pair is up there.
        let hasDuet = one == .duet || two == .duet
        let winner = podium(first, one, sits: false)
        let runnerUp = second.map { podium($0, two, sits: !hasDuet) }

        // "Other" gets whichever dancer isn't on a podium yet.
        let (dancer, scale): (String, Double) = if !hasDuet {
            ("duo-dance", 0.7)
        } else if one != .neuro, two != .neuro {
            ("neuro-dance3", 0.8)
        } else {
            ("evil-dance2", 0.8)
        }
        let other = others > 0 ? RecapPodium(
            kind: .other, name: "", minutes: others, height: height(others, atLeast: 110),
            sits: false, dancer: dancer, dancerScale: scale
        ) : nil

        let winnerOnRight = one == .evil || (one == .duet && two == .neuro)
        return (winnerOnRight ? [runnerUp, other, winner] : [winner, other, runnerUp]).compactMap(\.self)
    }

    /// The share of all listening, 0 to 100.
    func share(of podium: RecapPodium) -> Int {
        let total = recap.coverArtists.reduce(0) { $0 + $1.minutes }
        guard total > 0 else { return 0 }
        return Int((100 * Double(podium.minutes) / Double(total)).rounded())
    }
}
