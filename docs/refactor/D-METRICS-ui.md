# UI Layer D-Metrics (`Apps/` & `Packages/UI/`)

Static dependency, coupling, and Robert C. Martin package-metrics snapshot across all SwiftUI UI modules in `Packages/UI/` and `Apps/` (iOS, iPadOS, macOS, tvOS, watchOS) on branch `cursor/ui-refactor-7fe4`.

## Methodology

Each logical UI module is evaluated over its `.swift` source files using symbol-reference coupling across the single-target Xcode project:

- **Ca (Afferent Coupling):** Number of other repo modules referencing types declared in this module.
- **Ce (Efferent Coupling):** Number of external repo modules (UI, `Features/*`, `Domain`, `Data`, `Core`, `Platform`) referenced by this module.
- **A (Abstractness):** `Protocols / Total Declared Types`.
- **I (Instability):** `Ce / (Ca + Ce)` (`0.0` = maximally stable, `1.0` = maximally unstable).
- **D (Distance from Main Sequence):** `|A + I - 1.0|` (`0.0` = ideal balance on the Main Sequence).
- **Feat:** Distinct `Packages/Features/*` feature areas coupled directly by the UI module.
- **Singletons:** Distinct `*.shared` singleton references inside the UI module.

> **SwiftUI interpretation note:** Concrete SwiftUI `View` structs, `ViewModifier`s, and token namespaces (`AM`, `AppMotion`, `AppHaptic`) intentionally have `A ≈ 0`. Leaf screens should therefore trend toward `I → 1.0, D → 0.0` (easy to change, few incoming dependents), while high-`Ca` shared foundations (`Packages/UI/Accessibility`, `Packages/UI/Animations`) register high raw `D` because they are concrete value/enum APIs rather than protocol abstractions — which is healthy so long as their `Ce` remains minimal and free of feature/data leaks.

## Module Metrics Table

| Module | Files | LOC | Types | Proto | `#Preview` | Ca | Ce | A | I | D | Feat Deps | `.shared` Singletons |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `Packages/UI/Accessibility` | 1 | 720 | 7 | 0 | 0 | 14 | 3 | 0.00 | 0.18 | 0.82 | 1 | 1 (`HapticEngine`) |
| `Packages/UI/Animations` | 2 | 353 | 5 | 0 | 1 | 15 | 6 | 0.00 | 0.29 | 0.71 | 3 | 1 (`UIApplication`) |
| `Packages/UI/Components` | 2 | 150 | 3 | 0 | 2 | 12 | 9 | 0.00 | 0.43 | 0.57 | 3 | 0 |
| `Packages/UI/DesignSystem` | 1 | 10 | 0 | 0 | 0 | 0 | 1 | 0.00 | 1.00 | 0.00 | 0 | 0 |
| `Packages/UI/Themes` | 3 | 326 | 9 | 0 | 0 | 6 | 5 | 0.00 | 0.45 | 0.55 | 3 | 2 (`AppThemeStore`, `WidgetCenter`) |
| `Apps/iOS/Components` | 58 | 7,726 | 159 | 0 | 4 | 18 | 23 | 0.00 | 0.56 | 0.44 | 5 | 19 |
| `Apps/iOS/Navigation` | 1 | 439 | 6 | 0 | 1 | 8 | 20 | 0.00 | 0.71 | 0.29 | 5 | 9 |
| `Apps/iOS/Screens/Home` | 5 | 1,183 | 12 | 0 | 2 | 14 | 17 | 0.00 | 0.55 | 0.45 | 5 | 5 |
| `Apps/iOS/Screens/Library` | 53 | 8,892 | 138 | 0 | 0 | 17 | 20 | 0.00 | 0.54 | 0.46 | 4 | 18 |
| `Apps/iOS/Screens/Player` | 23 | 4,690 | 70 | 0 | 1 | 12 | 20 | 0.00 | 0.62 | 0.38 | 6 | 11 |
| `Apps/iOS/Screens/Search` | 3 | 1,139 | 20 | 0 | 0 | 4 | 17 | 0.00 | 0.81 | 0.19 | 6 | 4 |
| `Apps/iOS/Screens/Radio` | 5 | 1,233 | 22 | 0 | 0 | 12 | 15 | 0.00 | 0.56 | 0.44 | 5 | 3 |
| `Apps/iOS/Screens/Account` | 14 | 4,561 | 67 | 1 | 0 | 12 | 21 | 0.01 | 0.64 | 0.35 | 7 | 11 |
| `Apps/iOS/Screens/Splash` | 21 | 3,090 | 75 | 1 | 0 | 13 | 19 | 0.01 | 0.59 | 0.39 | 4 | 2 |
| `Apps/iOS/Screens/Bandle` | 30 | 1,470 | 26 | 0 | 0 | 1 | 14 | 0.00 | 0.93 | 0.07 | 5 | 4 |
| `Apps/iPadOS` | 1 | 325 | 7 | 0 | 2 | 1 | 10 | 0.00 | 0.91 | 0.09 | 2 | 1 (`AudioPlayerManager`) |
| `Apps/macOS` | 10 | 1,371 | 21 | 0 | 2 | 15 | 19 | 0.00 | 0.56 | 0.44 | 6 | 3 |
| `Apps/tvOS` | 14 | 2,553 | 35 | 0 | 3 | 17 | 21 | 0.00 | 0.55 | 0.45 | 7 | 2 |
| `Apps/watchOS` | 16 | 3,980 | 59 | 0 | 2 | 18 | 21 | 0.00 | 0.54 | 0.46 | 7 | 9 |

## Key Findings & Hotspots

### 1. Best-in-class low-D leaf modules
- `Apps/iOS/Screens/Bandle` (`D = 0.07`, `I = 0.93`, 30 small files averaging 49 LOC) and `Apps/iPadOS` (`D = 0.09`, `I = 0.91`) demonstrate ideal SwiftUI leaf modularity: small focused types, minimal incoming coupling, and clear ownership.

### 2. High-coupling hotspots (`.shared` singletons & cross-feature fans)
- **`Apps/iOS/Components` (`Ce = 23`, 19 `.shared` singletons):** Reusable components (`SongRow`, `MusicGridCard`, `HomeSections`, `PlaylistRow`) directly invoke `AudioPlayerManager.shared`, `DownloadManager.shared`, `FavoritesManager.shared`, and `PlaybackRowState.shared`. Passing action closures or `@Environment` dependencies from screen containers would reduce `Ce` and improve preview/test isolation.
- **`Apps/iOS/Screens/Library` (`LOC = 8,892`, 18 `.shared` singletons):** Largest screen group, with `PlaylistDetailView.swift` (972 lines) and `LibraryView.swift` (859 lines) above the 600-line guideline.
- **`Apps/iOS/Screens/Account` (`Feat Deps = 7`, 11 `.shared` singletons):** `QRApproveView.swift` (1,020 lines), `SettingsView.swift` (921 lines), and `AboutView.swift` (604 lines) are candidates for dedicated subview extraction PRs.
- **`Apps/watchOS` (`Feat Deps = 7`, 9 `.shared` singletons):** `PlayerView.swift` (675 lines after this refactor's cleanup) remains the only watchOS file over 600 lines.

### 3. Frozen-file compliance (`Scripts/check-file-growth.sh`)
- `Apps/iOS/Screens/Player/FullScreenPlayerView.swift`: untouched (1,276 lines).
- `Apps/iOS/Screens/Search/SearchView.swift`: **reduced by 2 lines** (1,015 → 1,013 lines) by removing `AnyView` from `SearchResultRow`.
- `Apps/iOS/Navigation/ContentView.swift`: untouched (439 lines).

### 4. Improvements delivered in this refactor
- **Eliminated `AnyView` type erasure** from `SongRow` / `SearchResultRow` (`Apps/iOS/Components/Shared/SongRow.swift`, `Apps/iOS/Screens/Search/SearchView.swift`) via generic `SongRow<Trailing: View>`.
- **Eliminated 11 duplicated environment/defaults subscriptions** in `Apps/watchOS` by consuming the root-injected `@Environment(\.appReduceMotion)` and `@Environment(\.appReduceEffects)` environment values.
- **Expanded `#Preview` coverage** from 2 total previews (plus 1 legacy `PreviewProvider`) to **20 `#Preview` blocks** spanning `Packages/UI`, `Apps/iOS`, `Apps/iPadOS`, `Apps/macOS`, `Apps/tvOS`, and `Apps/watchOS`, backed by shared zero-network `UIPreviewFixtures`.

## Recommended Follow-Up Refactors (Separate Stacked PRs)

1. **Inject playback/library actions into `Apps/iOS/Components`** (`SongRow`, `MusicGridCard`, `HomeSections`) via `@Environment` or action closures to drop `.shared` singleton count in `Apps/iOS/Components` from 19 toward ≤5.
2. **Split large non-frozen screens (>600 LOC)** one concern per PR:
   - `Apps/iOS/Screens/Account/QRApproveView.swift` (1,020 LOC)
   - `Apps/iOS/Screens/Library/PlaylistDetailView.swift` (972 LOC)
   - `Apps/iOS/Screens/Account/SettingsView.swift` (921 LOC)
   - `Apps/iOS/Screens/Library/LibraryView.swift` (859 LOC)
   - `Apps/iOS/Screens/Radio/RadioView.swift` (728 LOC)
   - `Apps/watchOS/Screens/Player/PlayerView.swift` (675 LOC)
3. **Split multi-screen files on macOS** (`Apps/macOS/Screens/HomeView.swift` currently houses `HomeView`, `SearchView`, `FavoritesView`, and `PlaylistDetailView`; `Apps/macOS/Components/SongRow.swift` houses `SongRow`, `StateMessage`, `SongShelf`, and `SongCard`) into one type per file per `swiftui-pro/references/views.md`.
