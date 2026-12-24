import SwiftUI

struct LyricsView: View {
    let lyrics: [LyricLine]
    let currentTime: TimeInterval
    var showTranslations: Bool = false
    var isLoading: Bool = false
    var didFail: Bool = false
    var hasNoLyrics: Bool = false
    let onSeek: (TimeInterval) -> Void
    var onRetry: (() -> Void)?
    /// False while the player is closed, when `currentTime` is a still rather
    /// than live. The first update after it turns true jumps to the current
    /// line instead of animating there: the lyrics have been standing still
    /// off screen, and a scroll and highlight change running from that stale
    /// line would play out under the opening transition.
    var isLive = true
    @Environment(\.appReduceMotion) private var reduceMotion
    /// `isLive` as of the previous update, so the update that turns it on can
    /// be told apart from the ones after it.
    @State private var wasLive = true

    private var scrollAnimation: Animation? {
        reduceMotion ? nil : AppMotion.gentle
    }

    private var animatesLineChanges: Bool {
        isLive && wasLive
    }

    private struct ScrollTarget: Equatable {
        let index: Int
        let isLive: Bool
    }

    private var currentIndex: Int {
        guard !lyrics.isEmpty else { return -1 }
        var lo = 0, hi = lyrics.count - 1, result = -1
        while lo <= hi {
            let mid = (lo + hi) / 2
            if lyrics[mid].time <= currentTime { result = mid; lo = mid + 1 }
            else { hi = mid - 1 }
        }
        return result
    }

    private var isIntro: Bool {
        guard let first = lyrics.first else { return false }
        return currentTime < first.time
    }

    var body: some View {
        if lyrics.isEmpty {
            emptyState
                .scrollsWhenTooTall()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            // Resolved once per pass. As a computed property read inside the
            // `ForEach`, the binary search ran again for every row built.
            let currentIndex = currentIndex
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        Spacer().frame(height: 0)
                        if let first = lyrics.first {
                            IntroDots(isActive: isIntro, startTime: first.time, currentTime: currentTime)
                                .id("intro-dots")
                                .padding(.vertical, 8)
                                .padding(.horizontal, 4)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    AppHaptic.selection.play()
                                    onSeek(0)
                                }
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel("Intro")
                                .accessibilityValue(introAccessibilityValue(startTime: first.time))
                                .accessibilityHint("Moves playback to the start of the song.")
                                .accessibilityAddTraits(isIntro ? .isSelected : [])
                                .accessibilityAction {
                                    AppHaptic.selection.play()
                                    onSeek(0)
                                }
                        }
                        ForEach(lyrics.indices, id: \.self) { index in
                            let line = lyrics[index]
                            // Index first: `isInstrumental` lowercases and trims
                            // the text on every call, and this runs per row on
                            // every playback tick.
                            LyricLineRow(
                                line: line,
                                index: index,
                                currentIndex: currentIndex,
                                currentTime: index == currentIndex && line.isInstrumental
                                    ? currentTime
                                    : nil,
                                animatesLineChanges: animatesLineChanges,
                                showTranslation: showTranslations,
                                isLive: isLive,
                                nextLineTime: index + 1 < lyrics.count ? lyrics[index + 1].time : nil,
                                onSeek: { time in
                                    scrollTo(line.id, proxy: proxy, animated: false)
                                    onSeek(time)
                                }
                            )
                            .equatable()
                            .id(line.id)
                        }
                        Spacer().frame(height: 120)
                    }
                    .padding(.horizontal, 28)
                }
                .scrollIndicators(.hidden)
                .mask {
                    VStack(spacing: 0) {
                        LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                            .frame(height: 12)
                        Color.black
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                            .frame(height: 60)
                    }
                }
                .onChange(of: ScrollTarget(index: currentIndex, isLive: isLive)) { old, new in
                    guard new.isLive else { return }
                    let animated = old.isLive
                    guard new.index != old.index || !animated else { return }
                    if new.index < 0 {
                        scrollTo("intro-dots", proxy: proxy, animated: animated)
                    } else if new.index < lyrics.count {
                        scrollTo(lyrics[new.index].id, proxy: proxy, animated: animated)
                    }
                }
                // `initial`, so a view first mounted while the player is
                // closed starts out not live rather than on the default.
                .onChange(of: isLive, initial: true) { _, live in
                    wasLive = live
                }
            }
        }
    }

    private func scrollTo(_ id: some Hashable, proxy: ScrollViewProxy, animated: Bool = true) {
        guard animated, let scrollAnimation else {
            proxy.scrollTo(id, anchor: .center)
            return
        }
        withAnimation(scrollAnimation) {
            proxy.scrollTo(id, anchor: .center)
        }
    }
}

private struct InstrumentalDots: View {
    let isActive: Bool
    let isPast: Bool
    let distance: Int
    let gapProgress: Double?
    let isPaused: Bool
    var body: some View {
        LyricsBouncingDots(
            isActive: isActive,
            progress: isActive ? gapProgress : nil,
            dotSize: isActive ? 12 : 9,
            color: dotColor,
            isPaused: isPaused
        )
    }

    private var dotColor: Color {
        if isActive { return .primary }
        if isPast { return .primary.opacity(0.35) }
        return .primary.opacity(0.55)
    }
}

struct LyricLineRow: View, Equatable {
    /// Every line is laid out at one size, current or not, as in Apple Music.
    /// The current line used to be set larger and bolder (30pt against 23pt),
    /// so a line wrapped differently the moment it became current: rows
    /// changed height by a whole line of text, under the scroll that was
    /// centring them. What tells the current line apart now changes no
    /// layout: scale, colour, blur and opacity.
    static let lineFontSize: CGFloat = 30
    static let translationFontSize: CGFloat = 18
    /// None: a style haptic fires on touch-down, so a scroll that starts on
    /// a line ticked without seeking. The seek plays the tick instead.
    static let pressHaptic: AppHaptic? = nil

    let line: LyricLine
    let index: Int
    let currentIndex: Int
    let currentTime: TimeInterval?
    let animatesLineChanges: Bool
    let showTranslation: Bool
    /// False while the player is closed; its looping dots stop then.
    var isLive = true
    let nextLineTime: TimeInterval?
    let onSeek: (TimeInterval) -> Void
    @Environment(\.appReduceMotion) private var reduceMotion
    private var isCurrent: Bool {
        index == currentIndex
    }

    private var isPast: Bool {
        index < currentIndex
    }

    private var distance: Int {
        abs(index - currentIndex)
    }

    private var gapProgress: Double? {
        guard isCurrent,
              let currentTime,
              let nextLineTime,
              nextLineTime > line.time
        else { return nil }
        let elapsed = currentTime - line.time
        let total = nextLineTime - line.time
        return max(0, min(1, elapsed / total))
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.line == rhs.line
            && lhs.index == rhs.index
            && lhs.currentIndex == rhs.currentIndex
            && lhs.currentTime == rhs.currentTime
            && lhs.animatesLineChanges == rhs.animatesLineChanges
            && lhs.showTranslation == rhs.showTranslation
            && lhs.isLive == rhs.isLive
            && lhs.nextLineTime == rhs.nextLineTime
    }

    var body: some View {
        Button {
            AppHaptic.selection.play()
            onSeek(line.time)
        } label: {
            Group {
                if line.isInstrumental {
                    InstrumentalDots(
                        isActive: isCurrent,
                        isPast: isPast,
                        distance: distance,
                        gapProgress: gapProgress,
                        isPaused: !isLive
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, isCurrent ? 10 : 6)
                } else {
                    VStack(alignment: .leading, spacing: isCurrent ? 6 : 3) {
                        Text(line.text)
                            .scaledSystemFont(size: Self.lineFontSize, weight: .bold)
                            .foregroundStyle(lineColor)
                            .modifier(LyricGlow(color: glowColor))
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        if showTranslation,
                           let translated = line.translatedText,
                           !translated.isEmpty,
                           translated != line.text
                        {
                            Text(translated)
                                .scaledSystemFont(size: Self.translationFontSize, weight: .medium)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .transition(translationTransition)
                        }
                    }
                    .padding(.vertical, isCurrent ? 10 : 6)
                }
            }
            .padding(.horizontal, 4)
            .blur(radius: lineBlur)
        }
        .buttonStyle(PressableButtonStyle(scale: 0.97, dim: 0.82, haptic: Self.pressHaptic))
        .scaleEffect(reduceMotion ? 1.0 : (isCurrent ? 1.0 : 0.92), anchor: .leading)
        .opacity(lineOpacity)
        .animation(lineAnimation, value: currentIndex)
        .animation(translationAnimation, value: showTranslation)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityValue(accessibilityValue)
        .accessibilityHint("Moves playback to this lyric.")
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
        .accessibilityAction(named: "Jump to Lyric") {
            AppHaptic.selection.play()
            onSeek(line.time)
        }
    }

    private var accessibilityLabel: String {
        line.isInstrumental ? String(localized: "Instrumental break") : line.text
    }

    private var accessibilityValue: String {
        var values = [lineStatus, formattedLyricTime(line.time)]
        if showTranslation,
           let translated = line.translatedText,
           !translated.isEmpty,
           translated != line.text
        {
            values.append(translated)
        }
        return values.joined(separator: ", ")
    }

    private var lineStatus: String {
        if isCurrent { return String(localized: "Current lyric") }
        if isPast { return String(localized: "Past lyric") }
        return String(localized: "Upcoming lyric")
    }

    private var lineAnimation: Animation? {
        reduceMotion || !animatesLineChanges ? nil : AppMotion.gentle
    }

    private var translationAnimation: Animation? {
        reduceMotion ? nil : AppMotion.quick
    }

    private var translationTransition: AnyTransition {
        reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity)
    }

    private var lineColor: Color {
        if isCurrent { return .primary }
        if isPast { return .primary.opacity(0.35) }
        return .primary.opacity(0.55)
    }

    /// A website theme haloes the current line in its primary, after the
    /// site's two-layer `text-shadow` on `.fullscreen-lyric-line.active` —
    /// though the text itself stays white, and the glow is a fraction of the
    /// site's full-strength one, which drowned the words at this size. Every
    /// other theme keeps the plain Apple Music line.
    private var themeHighlight: Color? {
        AppThemeStore.shared.palette?.primary
    }

    /// `nil` without a website theme, so those lines carry no shadow at all;
    /// `.clear` on a themed line that is not current, so the glow can fade
    /// between lines without the text changing identity.
    private var glowColor: Color? {
        guard let themeHighlight else { return nil }
        return isCurrent ? themeHighlight : .clear
    }

    private var lineBlur: CGFloat {
        // Depth-of-field: the active line stays crisp while lines soften with
        // distance, like Apple Music. Skipped under reduce motion, where the
        // constant refocusing would read as movement.
        guard !reduceMotion, !isCurrent else { return 0 }
        return min(2.0, 0.7 * CGFloat(distance))
    }

    private var lineOpacity: Double {
        if isCurrent { return 1.0 }
        if distance <= 2 { return 1.0 }
        return max(0.5, 1.0 - Double(distance - 2) * 0.1)
    }
}

private struct LyricGlow: ViewModifier {
    let color: Color?

    func body(content: Content) -> some View {
        if let color {
            // A tight rim and a soft bloom, the site's two layers at a
            // fraction of their strength.
            content
                .shadow(color: color.opacity(0.4), radius: 4)
                .shadow(color: color.opacity(0.25), radius: 14)
        } else {
            content
        }
    }
}

private func formattedLyricTime(_ seconds: TimeInterval) -> String {
    let clamped = max(0, Int(seconds.rounded()))
    return String(format: "%d:%02d", clamped / 60, clamped % 60)
}

private func introAccessibilityValue(startTime: TimeInterval) -> String {
    if startTime <= 1 {
        return String(localized: "No intro")
    }
    return String(localized: "First lyric at \(formattedLyricTime(startTime))")
}

private extension LyricsView {
    @ViewBuilder
    var emptyState: some View {
        if didFail {
            VStack(spacing: 14) {
                MusicEmptyState(
                    title: String(localized: "Couldn't load lyrics"),
                    message: String(localized: "Check your connection and try again."),
                    systemImage: "exclamationmark.bubble"
                )
                if let onRetry {
                    Button {
                        onRetry()
                    } label: {
                        Text("Retry")
                            .scaledSystemFont(size: 14, weight: .semibold)
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 9)
                            .background(
                                Capsule().fill(.primary.opacity(0.12))
                            )
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.94, dim: 0.78, haptic: .selection))
                    .padding(.top, 4)
                }
            }
            .padding(.horizontal, 28)
        } else if hasNoLyrics {
            MusicEmptyState(
                title: String(localized: "No lyrics for this song"),
                message: String(localized: "Lyrics will appear here when they are available."),
                systemImage: "quote.bubble"
            )
        } else {
            LyricsLoadingSkeleton(isPaused: !isLive)
        }
    }
}

private struct LyricsLoadingSkeleton: View {
    let isPaused: Bool

    var body: some View {
        LyricsBouncingDots(isActive: true, dotSize: 12, color: .primary.opacity(0.6), isPaused: isPaused)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Loading lyrics")
    }
}

private struct IntroDots: View {
    let isActive: Bool
    let startTime: TimeInterval
    let currentTime: TimeInterval
    @Environment(\.appReduceMotion) private var reduceMotion
    private var progress: Double {
        guard startTime > 0 else { return 1 }
        return max(0, min(1, currentTime / startTime))
    }

    var body: some View {
        LyricsBouncingDots(
            isActive: isActive,
            progress: isActive ? progress : nil,
            dotSize: 11,
            color: isActive ? .primary : .primary.opacity(0.4)
        )
        .opacity(isActive ? 1.0 : 0.3)
        .animation(reduceMotion ? nil : AppMotion.standard, value: isActive)
    }
}

#Preview("Lyrics View") {
    LyricsView(
        lyrics: UIPreviewFixtures.sampleLyrics,
        currentTime: 10.5,
        onSeek: { _ in }
    )
    .musicScreenBackground()
}
