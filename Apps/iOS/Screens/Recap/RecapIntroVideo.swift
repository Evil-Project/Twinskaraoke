import AVFoundation
import SwiftUI

/// The intro animation. It has no sound of its own.
struct RecapIntroVideo: View {
    /// Starts over whenever this changes.
    let visit: Int
    let isPlaying: Bool
    @Environment(\.scenePhase) private var scenePhase
    @State private var player = Self.makePlayer()

    var body: some View {
        RecapVideoLayer(player: player)
            .background(RecapPalette.introPaper)
            .accessibilityElement()
            .accessibilityLabel("Neuro and Evil Karaoke Recap intro animation")
            .accessibilityAddTraits(.isImage)
            // The slide after the intro is a new visit too, and fades in over
            // the frame the intro stopped at.
            .onChange(of: visit) { if isPlaying { player.seek(to: .zero) } }
            .onChange(of: runs, initial: true) { _, playing in
                if playing { player.play() } else { player.pause() }
            }
            .onDisappear { player.pause() }
    }

    /// Stops with the slide's clock, which only runs while the app is in front.
    private var runs: Bool { isPlaying && scenePhase == .active }

    private static func makePlayer() -> AVPlayer {
        let player = Bundle.main.url(forResource: "recap-intro", withExtension: "mp4").map(AVPlayer.init(url:)) ?? AVPlayer()
        player.isMuted = true
        player.allowsExternalPlayback = false
        return player
    }
}
