import Foundation

struct PlaylistMetadataStorage {
    let defaults: UserDefaults
    let key: String

    func load() -> [Playlist] {
        guard let data = defaults.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([Playlist].self, from: data)) ?? []
    }

    func reset() {
        defaults.removeObject(forKey: key)
    }

    func save(_ playlists: [Playlist]) {
        // Persist lightweight metadata only: songListDTOs embeds full song
        // arrays (~1MB for a 900-song playlist) and stays in memory. load()
        // still decodes older blobs that include the songs.
        let stripped = playlists.map {
            Playlist(
                id: $0.id,
                name: $0.name,
                songCount: $0.songCount,
                media: $0.media,
                mosaicMedia: $0.mosaicMedia,
                songListDTOs: nil,
                isPersonal: $0.isPersonal
            )
        }
        if let data = try? JSONEncoder().encode(stripped) {
            defaults.set(data, forKey: key)
        }
    }
}
