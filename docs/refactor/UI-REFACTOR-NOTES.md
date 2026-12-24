# UI / UX Refactor Notes

Branch: `cursor/ui-refactor-7fe4`
Scope: `Apps/` (iOS, iPadOS, macOS, tvOS, watchOS), `Packages/UI/`, and `Resources/Localization/Apple/Localizable.xcstrings`.
No edits were made to `Packages/Core/`, `Packages/Data/`, `Packages/Domain/`, or playback/auth/networking logic in `Packages/Features/`. No navigation architecture rewrites were performed.

## Summary of Changes by Platform

### Shared UI (`Packages/UI/`)
- **`Packages/UI/Animations/Apple/AppMotion.swift`:** Migrated `appReduceMotion` and `appReduceEffects` from manual `EnvironmentKey` structs to the SwiftUI `@Entry` macro (`swiftui-pro/references/api.md`), removing 14 lines of boilerplate while preserving exact defaults (`false`).
- **`Packages/UI/Components/Apple/UIPreviewFixtures.swift` (new):** Added reusable zero-network `Song`, `Playlist`, and `LyricLine` fixtures compiled into every Apple target so `#Preview` blocks across all platforms stay self-contained, offline-safe, and type-checked in Release builds.
- **`Packages/UI/Animations/Apple/LyricsBouncingDots.swift` & `Packages/UI/Components/Apple/PressableButtonStyle.swift`:** Added `#Preview` blocks demonstrating active/progress/inactive dot states and pressable button feedback.

### iOS (`Apps/iOS/`)
- **Removed `AnyView` type erasure:** Refactored `SongRow` (`Apps/iOS/Components/Shared/SongRow.swift`) to generic `SongRow<Trailing: View>` with a default `EmptyView` initializer, updating `SearchResultRow` in `Apps/iOS/Screens/Search/SearchView.swift` (shrinking frozen `SearchView.swift` by 2 lines). Also replaced bare `Image(systemName: "ellipsis")` in `SongRow`'s action menu with `Label("More Actions", systemImage: "ellipsis").labelStyle(.iconOnly)`.
- **Liquid Glass accessibility compliance:** Replaced bare `.glassEffect(in: Capsule())` in `QueueModeBackground` (`Apps/iOS/Components/Player/QueueComponents.swift`) with `.appGlassBackground(in: Capsule(), fallback: .appControlInactiveFill)` so Reduce Transparency and Increase Contrast are honoured per `twinskaraoke-design` and `AGENTS.md`. Adopted `AM.Spacing.m` in `QueueRow`.
- **Modern scroll-indicator & overlay/mask closures:** Replaced deprecated `ScrollView(..., showsIndicators: false)` with `.scrollIndicators(.hidden)` across `HomeSections.swift`, `NewSections.swift`, `ArtGalleryView.swift`, `LyricsView.swift`, and `AccountListRows.swift`. Updated soft-deprecated `.mask(...)` and `.overlay(...)` view-argument forms to closure builders in `LyricsView.swift` and `AccountListRows.swift`.
- **Motion & accessibility consistency:** Updated `SplashNoticeModifier` (`Apps/iOS/Screens/Splash/SplashDesignControls.swift`) to read `@Environment(\.appReduceMotion)` instead of raw `accessibilityReduceMotion`, use `AppMotion.snap`/`AppMotion.crossFade` and `AM` design tokens, and replace `.onTapGesture` dismissal with an accessible `Button` with a localized dismiss hint. Updated `SplashSlideScrollView` (`Apps/iOS/Screens/Splash/SplashWalkthroughView.swift`) to respect `appReduceMotion` with `AppMotion.snap`. Updated `IntroDots` (`Apps/iOS/Screens/Player/LyricsView.swift`) to use `AppMotion.standard`.
- **Previews added:** `SongRow.swift`, `QueueComponents.swift`, `HomeSections.swift`, `GlassComponents.swift`, `NewSections.swift`, `HomeView.swift`, `LyricsView.swift`.

### iPadOS (`Apps/iPadOS/`)
- **Fixed double-haptic stutter (`Apps/iPadOS/Components/HomeWideHero.swift`):** Both `WideSongHeroCard` and `WideHeroActionRow` previously fired `AppHaptic.selection.play()` inside their action closures *and* passed `haptic: .selection` to `PressableButtonStyle`. Changed those button styles to `haptic: nil` while keeping `haptic: .selection` on `NavigationLink` rows (which have no action closure), ensuring exactly one haptic per interaction (`twinskaraoke-design/references/haptics.md`).
- **Design tokens & Dynamic Type:** Replaced raw spacing/radius literals (`7`, `12`, `8`, `10`) with `AM.Spacing.*` and `AM.Radius.*`, scaled hero `minHeight` with `@ScaledMetric(relativeTo: .title2)`, expanded row line limits to 2 lines at `dynamicTypeSize.isAccessibilitySize`, used `Text(verbatim:)` for pre-localized strings, and combined row accessibility elements.
- **Previews added:** `#Preview("Wide Home Hero")` and `#Preview("Wide New Hero")`.

### macOS (`Apps/macOS/`)
- **Keyboard & VoiceOver accessibility:** Converted `SongCard` and `SongRow`'s play/pause artwork overlay (`Apps/macOS/Components/SongRow.swift`) from pointer-only `.onTapGesture` to accessible `Button`s with localized labels and hints. Upgraded icon-only buttons in `SongRow` (favorite), `PlayerBar` (previous, play/pause, next, repeat mode), and `SearchView` (clear search) to `Label(..., systemImage: ...).labelStyle(.iconOnly)` with `.help(...)` tooltips. Added `accessibilityLabel` to scrubber and volume sliders, marked decorative icons `accessibilityHidden(true)`, and added `.isHeader` trait on `SongShelf`.
- **Actionable error & empty states:** Extended `StateMessage` with optional `actionTitle` / `action` retry buttons and wired retry actions into `HomeView`, `FavoritesView`, `PlaylistDetailView`, and `LibraryView`. Added an explicit empty state to `HomeView` when both trending and latest lists are empty.
- **Motion & QR accessibility (`Apps/macOS/Screens/QRSignInPanel.swift`):** Replaced hardcoded `.easeOut(duration: 0.2)` with `reduceMotion ? nil : AppMotion.snap` reading `@Environment(\.appReduceMotion)`, and added an accessibility label + short-code value to the QR code panel.
- **Previews added:** `SongRow.swift` (`SongShelf` & `StateMessage`), `PlayerBar.swift`.

### tvOS (`Apps/tvOS/`)
- **Modern preview & scroll/mask APIs:** Migrated legacy `ContentView_Previews: PreviewProvider` (`Apps/tvOS/Navigation/ContentView.swift`) to `#Preview`. Replaced `showsIndicators: false` with `.scrollIndicators(.hidden)` in `HomeView.swift` and `TVLyricsView.swift`, updated `.mask(...)` to closure syntax, and replaced hardcoded `.easeInOut(duration: 0.4)` in `TVIntroDots` with `AppMotion.standard`.
- **Empty state & accessibility:** Added `TVEmptyState` fallback on tvOS `HomeView` when both shelves are empty. Updated `TVNowPlayingGlyph` (`Apps/tvOS/Components/TVComponents.swift`) to respect `@Environment(\.appReduceMotion)` and `@Environment(\.appReduceEffects)`. Added `.accessibilityAddTraits(.isHeader)` to `TVSectionHeader` and `.accessibilityAddTraits(.isButton)` to `TVSongCard`.
- **Previews added:** `ContentView.swift`, `TVLyricsView.swift`, `TVComponents.swift`.

### watchOS (`Apps/watchOS/`)
- **Consolidated Reduce Motion & semantic motion tokens across all 11 watchOS views:** `TwinskaraokeApp.swift` already injects `.injectReduceMotion()` at the root, yet 11 views (`ContentView`, `HomeView`, `RadioView`, `FavoritesView`, `SongsView`, `PlaylistsGridView`, `PlaylistDetailView`, `SearchView`, `AccountView`, `PlayerView`, `QueueView`) duplicated `@Environment(\.accessibilityReduceMotion)` + `@AppStorage("nk.respectReducedMotion")` and used hardcoded `.easeInOut(duration: 0.18 / 0.2 / 0.22)` curves. Replaced all 11 with `@Environment(\.appReduceMotion)` and `AppMotion.snap` / `AppMotion.quick`, removed dead unused animation properties in `HomeView` and `FavoritesView`, and made `WatchNowPlayingGlyph` also respect `@Environment(\.appReduceEffects)`.
- **Previews added:** `#Preview("Watch Song Rows & States")` in `Apps/watchOS/Navigation/ContentView.swift`.

### Localization (`Resources/Localization/Apple/Localizable.xcstrings`)
Added complete 8-language translations (`en`, `de`, `fi`, `fr`, `ja`, `uk`, `zh-Hans`, `zh-Hant`) with translator comments for all 4 new user-facing strings:
- `"Dismisses this notice."`
- `"Plays or pauses %@."`
- `"Sign-in QR code"`
- `"Trending songs and new releases will appear here."`

## Skill Rules Intentionally Not Applied

- **`swiftui-pro` (`@ContentBuilder`):** Kept `@ViewBuilder` in all edited/added files so the codebase continues to compile on Xcode 26 as required by `AGENTS.md` (CI builds on Xcode 27, local compatibility requires Xcode 26).
- **`swiftui-pro` (single type per file for untouched legacy files):** Multi-type legacy files (`Apps/macOS/Screens/HomeView.swift`, `Apps/macOS/Components/SongRow.swift`, `Apps/iOS/Components/Home/HomeSections.swift`) were kept in place rather than exploded into many file moves in the same PR; recommended as follow-up PRs in `D-METRICS-ui.md`.
- **`swiftui-liquid-glass` (`#available(iOS 26, *)` gate & bare `.glassEffect`):** Omitted `#available` gates because every deployment target is 26.0+, and routed iOS glass through `appGlassBackground(in:fallback:)` per `AGENTS.md` and `twinskaraoke-design`.
