import SDWebImage
import SwiftUI

struct RecapSiteArtworksSlide: View {
    let recap: KaraokeSiteRecap

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top)
            RecapArtworkRings(artworks: recap.artworks).recapRise(0.25)
            RecapSiteTitle(
                title: String(localized: "\(recap.artworkCount.formatted()) artworks", comment: "A large number of pictures."),
                text: String(
                    localized: "by \(recap.artistCount.formatted()) artists, all with permission.",
                    comment: "Karaoke Recap: follows “8,277 artworks”."
                )
            )
            RecapSiteCredit(
                faces: [
                    .init(id: "germaninfantry", url: recap.avatars["germaninfantry"]),
                    .init(id: "dodo8071795", url: recap.avatars["dodo8071795"]),
                ],
                text: String(
                    localized: "Artist permissions and art review by \("Gerfantry") and \("dodo").",
                    comment: "Karaoke Recap credits. Both placeholders are people's names."
                ),
                names: ["Gerfantry", "dodo"]
            )
        }
    }
}

/// Three rings of artworks. Every one comes to the front once.
private struct RecapArtworkRings: View {
    let artworks: [KaraokeSiteRecap.Artwork]

    @Environment(\.appReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.recapIsPaused) private var isPaused
    @State private var clock = ActiveAnimationClock()
    @State private var wall: RecapArtworkWall

    init(artworks: [KaraokeSiteRecap.Artwork]) {
        self.artworks = artworks
        _wall = State(initialValue: RecapArtworkWall(artworkCount: artworks.count))
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: DisplayRefreshRate.decorativeAnimationInterval, paused: !runs)) { context in
            let elapsed = clock.elapsed(at: context.date)
            ZStack {
                ForEach(wall.cards.indices, id: \.self) { ring in
                    ForEach(wall.cards[ring].indices, id: \.self) { card in
                        let pose = RecapArtworkWall.pose(ring: ring, card: card, elapsed: elapsed)
                        RecapArtworkCard(artwork: artworks[wall.cards[ring][card]])
                            // A new view for a new artwork, so the old picture
                            // never shows above the new name.
                            .id(wall.cards[ring][card])
                            .scaleEffect(pose.scale)
                            .opacity(pose.opacity)
                            .position(x: 216 + pose.x, y: 243 + 144 * Double(ring))
                            .zIndex(pose.scale)
                    }
                }
            }
        }
        .frame(width: RecapCard.size.width, height: RecapCard.size.height)
        .accessibilityElement()
        .accessibilityLabel("The top voted artwork of each artist, going round in three rows")
        .accessibilityAddTraits(.isImage)
        .onChange(of: runs, initial: true) { _, running in clock.setRunning(running, at: .now) }
        .onDisappear { clock.setRunning(false, at: .now) }
        .task(id: runs) { await turn() }
    }

    private var runs: Bool { !reduceMotion && !isPaused && scenePhase == .active }

    private func turn() async {
        guard runs else { return }
        while !Task.isCancelled {
            loadAhead()
            let next = Double(wall.step + 1) * RecapArtworkWall.stepDuration
            do { try await Task.sleep(for: .seconds(max(0, next - clock.elapsed(at: .now)))) } catch { return }
            wall.advance()
        }
    }

    private func loadAhead() {
        SDWebImagePrefetcher.shared.prefetchURLs(wall.upcoming.compactMap { URL(string: artworks[$0].imageUrl) })
    }
}

private struct RecapArtworkCard: View {
    let artwork: KaraokeSiteRecap.Artwork

    var body: some View {
        VStack(spacing: 1) {
            RecapRemotePicture(url: artwork.imageUrl)
                .frame(width: 98, height: 98)
                .overlay { Rectangle().strokeBorder(RecapPalette.pink, lineWidth: 2) }
            RecapText(text: artwork.artist, size: 13, lineHeight: 1.15)
                .foregroundStyle(RecapPalette.plum)
                .lineLimit(1)
                .frame(width: 98, height: 15)
        }
    }
}
