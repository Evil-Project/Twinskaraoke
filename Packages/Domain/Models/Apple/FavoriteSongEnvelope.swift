nonisolated struct FavoriteSongEnvelope: Decodable, Sendable {
    let song: Song?

    enum CodingKeys: String, CodingKey { case song, songData, songDTO, order }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedSong =
            (try? container.decode(Song.self, forKey: .song))
                ?? (try? container.decode(Song.self, forKey: .songData))
                ?? (try? container.decode(Song.self, forKey: .songDTO))

        // The favorites ordering lives on the *envelope*, not on the song inside
        // it. The nested song carries an `order` of its own that refers to some
        // playlist it belongs to and is unrelated here — the first favorite in the
        // list came back with a nested `order` of 0 while the envelope said 0, and
        // further down the two diverge entirely. Lifting the envelope's value onto
        // the song is what makes a favorite's position readable at all.
        let envelopeOrder = try? container.decodeIfPresent(Int.self, forKey: .order)
        song = decodedSong.map { $0.settingOrder(envelopeOrder) }
    }
}
