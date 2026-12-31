import SwiftUI

extension View {
    /// Plays the recap full screen while `isPresented`.
    func recapPlayer(isPresented: Binding<Bool>) -> some View {
        modifier(RecapPresenter(isPresented: isPresented))
    }
}

private struct RecapPresenter: ViewModifier {
    @Binding var isPresented: Bool
    private let store = RecapStore.shared

    func body(content: Content) -> some View {
        content
            .task { await store.loadIfNeeded() }
            .fullScreenCover(isPresented: $isPresented) {
                if let recap = store.recap {
                    RecapPlayerView(recap: recap, started: store.markWatched)
                }
            }
            // Signing out takes the recap with it.
            .onChange(of: store.recap == nil) { _, isGone in
                if isGone { isPresented = false }
            }
    }
}
