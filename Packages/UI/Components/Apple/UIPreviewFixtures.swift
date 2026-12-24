import Foundation

/// Zero-network sample models for SwiftUI `#Preview` blocks across all Apple
/// targets. Kept in `Packages/UI/Components/Apple/` so iOS, iPadOS, macOS,
/// tvOS, and watchOS previews share one consistent fixture set.
/// Not wrapped in `#if DEBUG` because Swift type-checks `#Preview` macros in
/// Release builds too (and the linker strips unused preview fixtures).
enum UIPreviewFixtures {
    static let sampleSong = Song(
        id: "preview-song-1",
        title: "Heart of Glass (Karaoke Mix)",
        duration: 214,
        absolutePath: nil,
        cloudflareID: nil,
        coverArt: nil,
        originalArtists: ["Blondie"],
        coverArtists: ["Neuro"],
        userUploaded: false
    )

    static let secondarySong = Song(
        id: "preview-song-2",
        title: "Virtual Insanity",
        duration: 229,
        absolutePath: nil,
        cloudflareID: nil,
        coverArt: nil,
        originalArtists: ["Jamiroquai"],
        coverArtists: ["Evil"],
        userUploaded: false
    )

    static let duetSong = Song(
        id: "preview-song-3",
        title: "Counting Stars (Duet)",
        duration: 257,
        absolutePath: nil,
        cloudflareID: nil,
        coverArt: nil,
        originalArtists: ["OneRepublic"],
        coverArtists: ["Neuro", "Evil"],
        userUploaded: false
    )

    static let sampleSongs: [Song] = [
        sampleSong,
        secondarySong,
        duetSong,
    ]

    static let samplePlaylist = Playlist(
        id: "preview-playlist-1",
        name: "Friday Night Karaoke",
        songCount: 3,
        media: nil,
        mosaicMedia: nil,
        songListDTOs: sampleSongs,
        isPersonal: false
    )

    static let sampleLyrics: [LyricLine] = [
        LyricLine(time: 4.0, text: "Once I had a love and it was a gas"),
        LyricLine(time: 9.5, text: "Soon turned out had a heart of glass"),
        LyricLine(time: 15.0, text: "Seemed like the real thing, only to find"),
        LyricLine(time: 20.5, text: "Mucho mistrust, love's gone behind"),
    ]
}
