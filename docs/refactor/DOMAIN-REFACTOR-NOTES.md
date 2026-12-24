# Domain refactor notes

The refactor preserves request construction, authentication, navigation, playback and queue behavior. All changes are in Core, Data, Domain, Artwork, Home, Library, unit tests and these notes. See [the dependency estimates](D-METRICS-domain.md) for the six affected folders.

## Responsibilities and dependencies

- **Song models.** Splitting playlist, search and payload types reduced `Song.swift` from 918 to 533 lines. `SongPayloadDecoder` owns the four list keys and the handling of malformed elements and favorite envelopes. The first decodable array wins, including an empty one. Playlist reads sort by persisted order. Generic reads preserve server order. Summaries can distinguish absent songs from an empty list.
- **Playlist summaries.** `PlaylistListItem` now delegates to `Playlist`. It keeps positive declared counts, falls back to the embedded count and always produces a public playlist. The duplicate fallback decode in `KaraokeAPIClient` was unreachable once both paths used the same initializer.
- **Search.** One decoder preserves totals on valid paged responses and returns an unknown total on the existing tolerant fallback. Library still uses the unfiltered page size for pagination. The live charts and Library pages keep an all-temporary list. Home snapshots and remote Library search exclude temporary songs even when none remain.
- **Image cache.** `ArtworkImageCache` handles SDWebImage calls and fallback binding cleanup. `CacheManager` owns the size limit, serial maintenance and observable sizes. Eviction still finishes before the updated size is published. Download storage imports only `UIApplication` from UIKit for protected-data availability.
- **SOLID trade-offs.** The shared rules remove duplicate decisions from callers. Existing closures continue to isolate network loading for tests. The adapter has one implementation and exposes only byte counts and callbacks. Core still names Artwork directly. If another backing store is needed, inject those operations at the composition point. No new dependency or single-implementation protocol was added.

## Names and callers

| Previous name | Current use |
| --- | --- |
| `KaraokeAPIClient.isStreamPlaceholder(_:)`, `LibrarySongsViewModel.isPlaceholder(_:)` | `song.isStreamPlaceholder` |
| `KaraokeAPIClient.droppingStreamPlaceholders(_:)` | `songs.droppingStreamPlaceholdersIfPossible()` |
| `decodeSongSearchResults(from:)`, Library's private `decodeSongs(from:)` | `KaraokeAPIClient.decodeSongSearchPage(from:)` and its `songs` result |
| `PlaylistListItem.asPlaylist()` | `item.playlist` |
| Repeated private `decodeSongs(from:forKey:)` helpers | `SongPayloadDecoder.decodePlaylistSongs(from:)` for ordered reads, `decodeSongs(from:)` for generic data |

`UserPlaylist.asPlaylist()` still converts personal playlists. Its callers are unchanged.

## UI handoff

No UI migration is required. `RemoteArtworkImage`, `PlayerAmbientBackground` and some account views still consume SDWebImage options directly. A future UI pass could consolidate those rendering choices behind the existing artwork view. Coordinate any changes to player presentation separately. The iOS fallback URL and credit on `Song` still consult `FallbackArtProvider`. Moving that lookup to presentation requires checking non-view consumers such as prefetching first.

## Verification scope

`SongSearchPageTests` covers totals, fallback shapes, malformed data and temporary titles. `PlaylistPayloadTests` covers key precedence, absent lists, ordering, favorite envelopes and public summary metadata. Existing order and count assertions now use the renamed APIs. The cache adapter uses the shared image cache, so no test clears a user's cache. A manual cache-clear check remains useful for confirming the displayed size after eviction.
