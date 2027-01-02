import SwiftUI

struct RecapSiteSoundbitesSlide: View {
    let recap: KaraokeSiteRecap
    /// Plays a line.
    let say: (Int) -> Void

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top)
            RecapSiteTitle(
                title: String(localized: "\(recap.soundbiteCount.formatted()) soundbites", comment: "A large number of short voice clips."),
                text: String(localized: "played \(recap.soundbitePlays.formatted()) times.", comment: "Karaoke Recap: follows “24,568 soundbites”.")
            )
            RecapVoices(soundbites: recap.soundbites, say: say)
            RecapSiteCredit(
                faces: [.init(id: "rachinova", url: recap.avatars["rachinova"])],
                text: String(
                    localized: "\("Rachinova") clipped \(recap.soundbitesByRachinova.formatted()) of them.",
                    comment: "Karaoke Recap credits: a person's name and how many soundbites they made."
                ),
                names: ["Rachinova"]
            )
        }
    }
}

/// More and more voices at once, each in its own place.
private struct RecapVoices: View {
    let soundbites: [KaraokeSiteRecap.Soundbite]
    let say: (Int) -> Void

    @Environment(\.appReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.recapIsPaused) private var isPaused
    @State private var clock = ActiveAnimationClock()
    @State private var schedule: RecapSoundbiteSchedule
    @State private var said = 0

    /// Left edge, top and tilt of each place.
    private static let places: [(x: CGFloat, y: CGFloat, degrees: Double)] = [
        (14, 168, -5), (222, 186, 4), (20, 284, 6), (214, 300, -4),
        (10, 398, -3), (226, 414, 7), (22, 506, 3), (216, 520, -6),
    ]

    init(soundbites: [KaraokeSiteRecap.Soundbite], say: @escaping (Int) -> Void) {
        self.soundbites = soundbites
        self.say = say
        _schedule = State(initialValue: RecapSoundbiteSchedule(seconds: soundbites.map(\.seconds)))
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: DisplayRefreshRate.decorativeAnimationInterval, paused: !runs)) { context in
            let elapsed = clock.elapsed(at: context.date)
            ZStack {
                ForEach(shown(at: elapsed), id: \.place) { entry in
                    let place = Self.places[entry.place]
                    let sway = reduceMotion ? 0 : sin(elapsed / 0.28 * .pi)
                    RecapVoice(soundbite: soundbites[entry.line], isMirrored: !entry.place.isMultiple(of: 2))
                        .rotationEffect(.degrees(place.degrees + 3 * sway))
                        .offset(x: 2 * sway, y: -1.5 * sway)
                        .recapPlaced(.topLeading, x: place.x, y: place.y)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("The most played soundbites, more and more of them at once")
        .accessibilityAddTraits(.isImage)
        .onChange(of: runs, initial: true) { _, running in clock.setRunning(running, at: .now) }
        .onDisappear { clock.setRunning(false, at: .now) }
        .task(id: runs) { await talk() }
    }

    private var runs: Bool { !reduceMotion && !isPaused && scenePhase == .active }

    /// With Reduce Motion, the first ones stay and nobody talks.
    private func shown(at elapsed: TimeInterval) -> [RecapSoundbiteSchedule.Entry] {
        guard reduceMotion else { return schedule.visible(at: elapsed) }
        return (0 ..< min(Self.places.count, soundbites.count)).map { .init(line: $0, place: $0, start: 0, end: 1) }
    }

    private func talk() async {
        guard runs else { return }
        while said < schedule.entries.count {
            let next = schedule.entries[said]
            do { try await Task.sleep(for: .seconds(max(0, next.start - clock.elapsed(at: .now)))) } catch { return }
            say(next.line)
            said += 1
        }
    }
}

private struct RecapVoice: View {
    let soundbite: KaraokeSiteRecap.Soundbite
    let isMirrored: Bool

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            if isMirrored {
                bubble
                face
            } else {
                face
                bubble
            }
        }
        .fixedSize()
    }

    private var face: some View {
        Color.clear
            .overlay {
                if let image = RecapArt.image("voice-\(known)", type: "jpg") {
                    Image(uiImage: image).resizable().scaledToFill()
                }
            }
            .frame(width: 72, height: 72)
            .clipped()
            .overlay { Rectangle().strokeBorder(border, lineWidth: 2.5) }
    }

    private var bubble: some View {
        RecapHugging(maxWidth: 108) {
            RecapText(text: soundbite.text, size: soundbite.text.count > 24 ? 14 : 17, lineHeight: 1.15)
                .foregroundStyle(known == "evil" ? .white : RecapPalette.plum)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(fill)
        .overlay { Rectangle().strokeBorder(border, lineWidth: 2.5) }
        .padding(.bottom, 30)
    }

    private var known: String { ["neuro", "evil", "vedal"].contains(soundbite.who) ? soundbite.who : "other" }

    private var border: Color {
        switch known {
        case "neuro": RecapPalette.neuro
        case "evil": RecapPalette.evil
        case "vedal": RecapPalette.vedal
        default: RecapPalette.guest
        }
    }

    private var fill: Color {
        switch known {
        case "neuro": RecapPalette.podiumNeuro
        case "evil": RecapPalette.night
        case "vedal": RecapPalette.vedalBubble
        default: RecapPalette.guestBubble
        }
    }
}

/// As wide as its text needs, up to a limit where the text wraps.
private struct RecapHugging: Layout {
    let maxWidth: CGFloat

    func sizeThatFits(proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(.init(width: maxWidth, height: nil)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: .init(bounds.size))
    }
}
