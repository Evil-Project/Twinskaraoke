import SwiftUI
import UIKit

extension Color {
    /// Creates a SwiftUI color from the validated six-digit splash color value.
    init(splashHex: String) {
        let value = UInt32(splashHex.dropFirst(), radix: 16) ?? 0
        self.init(.sRGB, red: Double((value >> 16) & 255) / 255,
                  green: Double((value >> 8) & 255) / 255, blue: Double(value & 255) / 255, opacity: 1)
    }
}

/// Shared by the mandatory runtime and the Studio preview. No paging gestures.
struct SplashWalkthroughView: View {
    let content: SplashContent
    let index: Int
    var errorMessage: String? = nil
    var busy = false
    var websiteCompleted = false
    let back: () -> Void
    let next: () -> Void
    let complete: () -> Void
    let retry: () -> Void
    @AccessibilityFocusState private var titleFocused: Bool
    @Environment(\.appReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Which way the next slide change travels. Set before the coordinator
    /// moves, so the outgoing slide leaves on the side the new one pushes it.
    @State private var movesForward = true
    @ScaledMetric(relativeTo: .body) private var topBarHeight = 44.0
    /// Room kept clear on each side of the progress for the Back button.
    @ScaledMetric(relativeTo: .body) private var backButtonReserve = 88.0

    private var slide: SplashSlide { content.slides[index] }
    private var foreground: Color { Color(splashHex: slide.textColor) }
    private var isLastSlide: Bool { index == content.slides.count - 1 }
    var body: some View {
        Group {
            if let website = slide.website, !websiteCompleted, errorMessage == nil {
                SplashWebsiteView(website: website, advance: goForward)
                    .id(slide.id)
            } else {
                nativePage
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(foreground)
        .background(SplashSlideBackground(slide: slide).ignoresSafeArea())
        .tint(foreground)
        .interactiveDismissDisabled()
        .onChange(of: index) { _, _ in titleFocused = true }
        .onAppear { titleFocused = true }
    }

    /// Laid out like Apple's setup screens: Back and the page dots in a top
    /// bar, the slide in a readable column, one full-width button to go on.
    private var nativePage: some View {
        VStack(spacing: 0) {
            topBar
            GeometryReader { geometry in
                SplashSlideScrollView {
                    Group {
                        if let releaseNotes = slide.releaseNotes {
                            SplashReleaseNotesView(notes: releaseNotes, title: slide.title,
                                                   version: content.targetVersion, build: content.targetBuild)
                        } else if slide.website != nil {
                            Group {
                                if websiteCompleted { Text("Website step complete.") }
                                else { Text("Saving website progress.") }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(AM.Spacing.xl)
                        } else {
                            SplashSlideRenderer(slide: slide, viewport: geometry.size)
                        }
                    }
                    .accessibilityFocused($titleFocused)
                }
                .id("\(content.fingerprint)-\(index)")
                .transition(slideTransition)
            }
            .clipped()
            .animation(reduceMotion ? AppMotion.crossFade : AppMotion.standard, value: index)
            bottomBar
        }
    }

    private var slideTransition: AnyTransition {
        if reduceMotion { return .opacity }
        return .push(from: movesForward ? .trailing : .leading)
    }

    private var topBar: some View {
        ZStack {
            // A long walkthrough's dots would run under Back or off screen;
            // it shows "Welcome · 3 of 30" instead.
            ViewThatFits(in: .horizontal) {
                SplashPageDots(count: content.slides.count, current: index)
                progressText.font(.subheadline)
            }
            .padding(.horizontal, backButtonReserve)
            .accessibilityRepresentation { progressAccessibilityLabel }
            .accessibilityIdentifier("Splash.Progress")
            if index > 0 {
                Button(action: goBack) {
                    Label("Back", systemImage: "chevron.backward")
                        // At accessibility sizes the word would run into the dots.
                        .labelStyle(BackLabelStyle(iconOnly: typeSize.isAccessibilitySize))
                }
                .font(.body.weight(.semibold))
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("Back"))
                .frame(maxWidth: .infinity, alignment: .leading)
                .disabled(busy || errorMessage != nil)
                .accessibilityIdentifier("Splash.Back")
            }
        }
        .frame(minHeight: topBarHeight)
        .padding(.horizontal, AM.Spacing.screenMargin)
    }

    private var bottomBar: some View {
        VStack(spacing: AM.Spacing.m) {
            if let errorMessage {
                Text(errorMessage).font(.callout).fixedSize(horizontal: false, vertical: true)
                Button("Retry", action: retry).buttonStyle(.bordered)
                    .accessibilityIdentifier("Splash.Retry")
            }
            Button(action: goForward) {
                Text(verbatim: isLastSlide ? content.finalLabel : content.nextLabel)
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .foregroundStyle(Color(splashHex: slide.backgroundColor))
            .disabled(busy || errorMessage != nil)
            .accessibilityIdentifier(isLastSlide ? "Splash.Complete" : "Splash.Next")
        }
        .frame(maxWidth: 680)
        .padding(AM.Spacing.xl)
    }

    /// One whole phrase per walkthrough kind, so translators never see the kind
    /// as a word dropped into a sentence.
    private var progressText: Text {
        let slide = index + 1, total = content.slides.count
        return switch content.kind {
        case .install: Text("Welcome · \(slide) of \(total)", comment: "Welcome walkthrough progress: current slide and slide count.")
        case .update: Text("Update · \(slide) of \(total)", comment: "What's New walkthrough progress: current slide and slide count.")
        }
    }
    private var progressAccessibilityLabel: Text {
        let slide = index + 1, total = content.slides.count
        return switch content.kind {
        case .install: Text("Welcome, slide \(slide) of \(total)", comment: "VoiceOver: welcome walkthrough progress, current slide and slide count.")
        case .update: Text("Update, slide \(slide) of \(total)", comment: "VoiceOver: What's New walkthrough progress, current slide and slide count.")
        }
    }

    private func goBack() {
        movesForward = false
        AppHaptic.dismiss.play()
        back()
    }

    private func goForward() {
        movesForward = true
        AppHaptic.commit.play()
        advance()
    }

    private func advance() {
        if index == content.slides.count - 1 {
            complete()
        } else {
            next()
        }
    }
}

/// Chevron and title, or the chevron alone. The button keeps "Back" as its
/// VoiceOver label either way.
private struct BackLabelStyle: LabelStyle {
    let iconOnly: Bool

    func makeBody(configuration: Configuration) -> some View {
        if iconOnly {
            configuration.icon
        } else {
            HStack(spacing: AM.Spacing.xs) {
                configuration.icon
                configuration.title
            }
        }
    }
}

/// A slide's scroll view, which says when there is more of the slide below.
///
/// A long slide used to run straight into the buttons and stop mid-line, with
/// nothing to say it could be scrolled. The bottom edge now fades while there
/// is more below it, and the indicator flashes once when the slide opens.
/// Short slides, which fit, keep a hard edge so nothing at their foot fades.
private struct SplashSlideScrollView<Content: View>: View {
    @ViewBuilder let content: Content
    @State private var hasMoreBelow = false

    var body: some View {
        ScrollView {
            content
        }
        .scrollIndicatorsFlash(onAppear: true)
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.visibleRect.maxY < geometry.contentSize.height - 1
        } action: { _, moreBelow in
            hasMoreBelow = moreBelow
        }
        .mask {
            VStack(spacing: 0) {
                Color.black
                LinearGradient(
                    colors: [.black, hasMoreBelow ? .clear : .black],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 36)
            }
            .animation(.easeInOut(duration: 0.2), value: hasMoreBelow)
        }
    }
}

struct SplashRootView: View {
    private let coordinator = SplashCoordinator.shared
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.layoutDirection) private var layoutDirection
    private var walkthroughDirection: LayoutDirection {
        #if DEBUG
        if AppRuntime.isUITestMode && ProcessInfo.processInfo.arguments.contains("-UITestSplashRTL") { return .rightToLeft }
        #endif
        return layoutDirection
    }
    private var isStudioTest: Bool {
        #if DEBUG
        return AppRuntime.isUITestMode && ProcessInfo.processInfo.arguments.contains("-UITestSplashStudio")
        #else
        return false
        #endif
    }
    var body: some View {
        Group {
            if isStudioTest {
                #if DEBUG
                SplashStudioTestingHost()
                #endif
            } else if coordinator.isBlocking {
                if let active = coordinator.active {
                    let renderedIndex = coordinator.index
                    SplashWalkthroughView(content: active, index: renderedIndex,
                                          errorMessage: coordinator.errorMessage, busy: coordinator.isSaving,
                                          websiteCompleted: coordinator.hasPassedCurrentSlide,
                                          back: { coordinator.back(expectedFingerprint: active.fingerprint, expectedIndex: renderedIndex) },
                                          next: { coordinator.next(expectedFingerprint: active.fingerprint, expectedIndex: renderedIndex) },
                                          complete: { coordinator.complete(expectedFingerprint: active.fingerprint, expectedIndex: renderedIndex) },
                                          retry: coordinator.retry)
                        .environment(\.layoutDirection, walkthroughDirection)
                } else {
                    VStack(spacing: 20) {
                        if let error = coordinator.errorMessage {
                            Text(error).multilineTextAlignment(.center)
                            Button("Retry", action: coordinator.retry).buttonStyle(.borderedProminent)
                        } else { ProgressView("Loading walkthrough") }
                    }.padding(30).frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color(.systemBackground).ignoresSafeArea())
                }
            } else { ContentView() }
        }
        .onOpenURL { url in
            // ContentView handles links once mounted; this root owns links while gated.
            if coordinator.isBlocking, let route = AppRoute(url: url) { AppRouter.shared.open(route) }
        }
        .onAppear {
            // `.inactive`, not `.active`, is the phase a cold launch first
            // appears in. Waiting for `.active` drew this view's loading
            // branch for the first frames of every launch and held the whole
            // app back until activation, even with every walkthrough already
            // complete. Only a background launch waits for the scene.
            if scenePhase != .background { coordinator.foreground() }
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active { coordinator.foreground() } }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.protectedDataDidBecomeAvailableNotification)) { _ in
            coordinator.foreground()
        }
    }
}
