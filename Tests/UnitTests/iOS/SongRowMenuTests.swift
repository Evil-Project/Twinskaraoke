import SwiftUI
import Testing
import UIKit
@testable import Twinskaraoke

/// The "…" of a song row is a borderless menu, because other styles make a long
/// list stutter. A borderless button paints its label in the tint colour unless
/// the label names its own.
@MainActor
struct SongRowMenuTests {
    /// Not a Neuro cover or an upload: those without artwork ask the server for some.
    private static let song = UITestFixtures.song(
        id: "row-menu", title: "Hero", originalArtists: ["Mili"], coverArtists: [], userUploaded: false
    )

    @Test(arguments: [ColorScheme.light, .dark])
    func theDotsOfASongRowStayGray(scheme: ColorScheme) async throws {
        try await expectGrayDots(in: SongRow(song: Self.song, size: .regular, showsArtwork: false), scheme: scheme)
    }

    @Test(arguments: [ColorScheme.light, .dark])
    func theDotsOfAQueueRowStayGray(scheme: ColorScheme) async throws {
        let row = QueueRow(song: Self.song, position: 2, isPlayingNext: false, onPlay: {}, onRemove: {})
            .environment(AudioPlayerManager.shared)
        try await expectGrayDots(in: row, scheme: scheme)
    }

    private func expectGrayDots(
        in row: some View, scheme: ColorScheme, sourceLocation: SourceLocation = #_sourceLocation
    ) async throws {
        let row = row
            .background(Color(.systemBackground))
            .tint(.red)
            .environment(\.colorScheme, scheme)
        let host = UIHostingController(rootView: row)
        host.safeAreaRegions = []
        let window = makeTestWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 64))
        window.rootViewController = host
        window.isHidden = false
        defer {
            window.isHidden = true
            window.rootViewController = nil
        }

        // The menu is the last 44 points of the row.
        let menu = CGRect(x: 320 - 44, y: 10, width: 44, height: 44)
        var colors = Self.colors(in: menu, of: host.view)
        let deadline = ContinuousClock.now + .seconds(10)
        while colors.count < 2, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(20))
            colors = Self.colors(in: menu, of: host.view)
        }
        try #require(colors.count > 1, "The dots were not drawn.", sourceLocation: sourceLocation)
        let tinted = colors.filter { ($0.max() ?? 0) - ($0.min() ?? 0) > 12 }
        #expect(tinted.isEmpty, "Expected only shades of gray.", sourceLocation: sourceLocation)
    }

    /// Red, green and blue of every different pixel in `rect`.
    private static func colors(in rect: CGRect, of view: UIView) -> Set<[UInt8]> {
        let side = Int(rect.width)
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let picture = UIGraphicsImageRenderer(size: rect.size, format: format).image { _ in
            let origin = CGPoint(x: -rect.minX, y: -rect.minY)
            view.drawHierarchy(in: CGRect(origin: origin, size: view.bounds.size), afterScreenUpdates: true)
        }
        guard let image = picture.cgImage,
              let context = CGContext(
                  data: &pixels, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              )
        else { return [] }
        context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
        return Set(stride(from: 0, to: pixels.count, by: 4).map { Array(pixels[$0 ..< $0 + 3]) })
    }
}
