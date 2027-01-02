import SwiftUI

/// Which of the two recaps to play.
enum RecapKind: Identifiable {
    case personal, site
    var id: Self { self }
}

extension View {
    /// Plays a recap full screen while there is one in `kind`.
    func recapPlayer(_ kind: Binding<RecapKind?>) -> some View {
        modifier(RecapPresenter(kind: kind))
    }
}

private struct RecapPresenter: ViewModifier {
    @Binding var kind: RecapKind?
    private let announcements = RecapAnnouncements.shared

    func body(content: Content) -> some View {
        content
            .task { await announcements.load() }
            .fullScreenCover(item: $kind) { first in
                RecapFullScreen(first: first, announcements: announcements) { kind = nil }
            }
            // Signing out takes the recap with it.
            .onChange(of: announcements.personal.recap == nil) { _, isGone in
                if isGone, kind == .personal { kind = nil }
            }
    }
}

/// Both recaps lead to each other, without leaving the full screen.
private struct RecapFullScreen: View {
    let announcements: RecapAnnouncements
    let close: () -> Void
    @State private var kind: RecapKind

    init(first: RecapKind, announcements: RecapAnnouncements, close: @escaping () -> Void) {
        self.announcements = announcements
        self.close = close
        _kind = State(initialValue: first)
    }

    var body: some View {
        if kind == .personal, let recap = announcements.personal.recap {
            RecapPlayerView(
                recap: recap,
                started: { announcements.watched(.personal) },
                openSiteRecap: announcements.site.recap == nil ? nil : { kind = .site },
                close: close
            )
        } else if kind == .site, let recap = announcements.site.recap {
            RecapSitePlayerView(
                recap: recap,
                started: { announcements.watched(.site) },
                openPersonalRecap: announcements.personal.recap == nil ? nil : { kind = .personal },
                close: close
            )
        } else {
            // Gone while it was open, as after signing out.
            RecapPalette.paper.ignoresSafeArea().onAppear(perform: close)
        }
    }
}
