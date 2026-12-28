import SwiftUI

/// The mini player.
///
/// This is only the bar's *content*. It is hosted in iOS 26's
/// `tabViewBottomAccessory` slot — the one Apple Music uses — so the system
/// supplies the glass, the merge into the minimized tab bar, and the bottom
/// content inset for every screen underneath. Those three things are most of
/// what the library this replaces reached for private API to approximate, and
/// none of them are ours to get wrong any more.
///
/// The root owns the opening gesture so native accessory rehosting cannot
/// replace its recognizer during a contact. This content reports its bounds
/// and transport bounds: control taps remain local, while upward drags can
/// start anywhere in the bar.
struct MiniPlayerBar: View {
    @Environment(ShimejiEngine.self) private var shimejiEngine
    /// `.inline` once the tab bar has minimized and the accessory has merged
    /// into it, `.expanded` at full size, `nil` outside a `TabView` — which is
    /// the iPad sidebar, where the bar sits in a `safeAreaBar` instead and
    /// should look like the full-size one.
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement
    @Environment(\.appReduceMotion) private var reduceMotion

    private let snapshot = NowPlayingSnapshotState.shared
    private let presentation = NowPlayingPresentation.shared
    /// This instance's claim on the reported bar frame. The accessory slot
    /// rehosts the bar, and the new instance can report before the old one's
    /// `onDisappear`; see `NowPlayingPresentation.FrameReports`.
    @State private var frameOwner = UUID().uuidString

    /// Matches the artwork the old bar drew: LNPopupBar sized its image as
    /// `barHeight - 18`, so 40pt at the full 58pt height and 30pt at the
    /// minimized 48pt one. Keeping the numbers means the bar does not visibly
    /// change size on the day the library comes out.
    private var artworkSize: CGFloat {
        isInline ? 30 : 40
    }

    private var isInline: Bool {
        placement == .inline
    }

    var body: some View {
        HStack(spacing: 10) {
            artwork
            // No `Spacer` between the titles and the controls. The titles now
            // grow to fill, and a `Spacer` is flexible too — SwiftUI would split
            // the free width between them, so a title would start scrolling with
            // half the bar sitting empty next to it. The trailing padding keeps
            // the gap the `Spacer(minLength: 8)` used to guarantee.
            titles
                .padding(.trailing, 8)
            MiniPlayerTransportControls(
                isPlaying: snapshot.isPlaying,
                isRadioMode: snapshot.isRadioMode,
                showsNext: !isInline
            )
            .background(MiniPlayerTouchRegion(isTransport: true))
        }
        .padding(.horizontal, 12)
        // Leading-anchored and clipped so the contents stay put and never spill
        // while the container is between its two sizes — the placement flips at
        // the start of the transition, so for a moment the contents are
        // expanded-shaped inside an inline-sized accessory.
        //
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: isInline ? 48 : 58)
        .clipped()
        // Inherit the tab transition's transaction. Clearing animation here
        // makes the forced reveal snap its content into the moving container.
        // Do not add a separate content animation with a competing duration.
        // Include the gaps and vertical padding in the visible touch region.
        .contentShape(.rect)
        // The root's window recognizer owns the contact across native accessory
        // host changes. This marker supplies its bounds; control taps stay local.
        .background(MiniPlayerTouchRegion())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("MiniPlayerBar")
        .accessibilityLabel("Now Playing")
        .accessibilityValue(accessibilityValue)
        .accessibilityHint("Opens the full-screen player.")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction {
            presentation.expand()
        }
        // Shimeji rest on the bar's top edge. Reporting the frame as SwiftUI
        // lays it out replaces the half-second poll that was the only way to
        // follow a `UIView` the app did not own — which is why sprites used to
        // lag the bar whenever the tab bar minimized.
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .global)
        } action: { frame in
            shimejiEngine.miniPlayerY = frame.height > 0 ? frame.minY : nil
            presentation.reportBarFrame(frame, owner: frameOwner)
        }
        .onDisappear {
            shimejiEngine.miniPlayerY = nil
            presentation.removeBarFrame(owner: frameOwner)
        }
    }

    // MARK: - Pieces

    @ViewBuilder
    private var artwork: some View {
        // A ZStack, not a Group, so the outgoing and incoming images can
        // overlap for the crossfade: under a Group the HStack would lay the
        // pair out side by side for the length of the transition.
        ZStack {
            if let image = snapshot.artwork {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    // A new image is a new view, so a track change fades
                    // between covers the way Apple Music's bar does instead
                    // of swapping them in a single frame.
                    .id(ObjectIdentifier(image))
                    .transition(.opacity)
            } else {
                MusicArtworkPlaceholder(cornerRadius: AM.Radius.thumb)
                    .transition(.opacity)
            }
        }
        .frame(width: artworkSize, height: artworkSize)
        .clipShape(RoundedRectangle(cornerRadius: AM.Radius.thumb, style: .continuous))
        // Keyed on the image alone and applied before the settling opacity
        // below, which must still snap: the landing hands over at an exact
        // endpoint and a fade there would show two covers at once.
        .animation(
            reduceMotion ? nil : AppMotion.easeInOut(duration: 0.25),
            value: snapshot.artwork.map(ObjectIdentifier.init)
        )
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .global)
        } action: { frame in
            presentation.reportBarArtworkFrame(frame)
        }
        // Keep the thumbnail until the advancing player background covers it;
        // the opening morph is now clipped to that background.
        // During the release-only landing, one cover moves into this slot.
        // Restore the native image at the exact endpoint, without a crossfade.
        .opacity(presentation.isSettlingArtwork ? 0 : 1)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    /// Title over artist in both placements, the way Apple Music stacks them:
    /// the title carries the weight and the artist is plainly lighter beneath
    /// it, so the pair reads as one item at a glance rather than two labels.
    ///
    /// The minimized bar keeps both lines and just drops a type size. An
    /// earlier version hid the artist there to save room, which lost the one
    /// piece of information that tells two versions of the same song apart.
    ///
    /// Both lines scroll when they outgrow the bar, which is what makes keeping
    /// the artist in the minimized placement affordable: there is very little
    /// room there, and truncating to "Bohemian Rha…" tells you less than a line
    /// that eventually shows all of it. Paused while the full-screen player is
    /// up — the bar is behind it, and nothing should be scrolling out of sight.
    /// While nothing plays, they scroll once and rest. A failure keeps
    /// scrolling: it is the reason nothing plays.
    private var titles: some View {
        VStack(alignment: .leading, spacing: 0) {
            MarqueeText(
                text: snapshot.title,
                font: titleFont,
                color: .primary,
                gap: Self.marqueeGap,
                isPaused: presentation.isExpanded,
                repeats: snapshot.isPlaying
            )
            if let failure = snapshot.failureMessage {
                MarqueeText(
                    text: failure,
                    font: subtitleFont,
                    color: .red,
                    gap: Self.marqueeGap,
                    isPaused: presentation.isExpanded
                )
            } else if !snapshot.subtitle.isEmpty {
                MarqueeText(
                    text: snapshot.subtitle,
                    font: subtitleFont,
                    color: .secondary,
                    gap: Self.marqueeGap,
                    isPaused: presentation.isExpanded,
                    repeats: snapshot.isPlaying
                )
            }
        }
        .accessibilityHidden(true)
    }

    /// Tighter than the marquee's default, which is sized for the full-screen
    /// player. At 48pt a quarter of the minimized pill would be blank as the
    /// title wraps.
    private static let marqueeGap: CGFloat = 28

    private var titleFont: Font {
        isInline ? .caption.weight(.semibold) : AM.Font.rowCompactTitle.weight(.semibold)
    }

    /// Explicitly `.regular`: the artist should never inherit the title's
    /// weight, which is the whole contrast the pair is built on.
    private var subtitleFont: Font {
        isInline ? .caption2.weight(.regular) : AM.Font.rowCompactSubtitle.weight(.regular)
    }

    private var accessibilityValue: String {
        let detail = snapshot.failureMessage ?? snapshot.subtitle
        return detail.isEmpty ? snapshot.title : "\(snapshot.title), \(detail)"
    }
}

/// Play/pause and next, as their own hit targets. Internal so tests can
/// render it.
///
/// `Equatable` on just the two flags that change what is drawn: the closures
/// are recreated on every rebuild of the parent and would otherwise defeat
/// SwiftUI's own equality check, redrawing the buttons on every snapshot tick.
struct MiniPlayerTransportControls: View, Equatable {
    let isPlaying: Bool
    let isRadioMode: Bool
    let showsNext: Bool

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.isPlaying == rhs.isPlaying
            && lhs.isRadioMode == rhs.isRadioMode
            && lhs.showsNext == rhs.showsNext
    }

    var body: some View {
        HStack(spacing: 8) {
            Button {
                AudioPlayerManager.shared.togglePlayPause()
            } label: {
                Image(systemName: playPauseSymbol)
                    .contentTransition(.symbolEffect(.replace))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(PressableButtonStyle(scale: 0.86, dim: 0.65, haptic: .commit))
            .accessibilityLabel(playPauseAccessibilityLabel)
            .accessibilityHint(
                isRadioMode ? "Controls the live radio stream." : "Controls the current song."
            )

            // Radio has nothing to skip to, and the minimized bar has no room.
            if showsNext, !isRadioMode {
                Button {
                    AudioPlayerManager.shared.skipToNext()
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(PressableButtonStyle(scale: 0.86, dim: 0.65, haptic: .selection))
                .accessibilityLabel("Next track")
                .accessibilityHint("Skips to the next song.")
            }
        }
        // Fixed 44pt targets in a clipped bar, as in the full player.
        .playerControlGlyphScaling()
    }

    private var playPauseAccessibilityLabel: String {
        if isRadioMode {
            return isPlaying ? String(localized: "Stop live radio") : String(localized: "Play live radio")
        }
        return isPlaying ? String(localized: "Pause") : String(localized: "Play")
    }

    private var playPauseSymbol: String {
        if isRadioMode {
            return isPlaying ? "stop.fill" : "play.fill"
        }
        return isPlaying ? "pause.fill" : "play.fill"
    }
}
