import SwiftUI

struct RecapSiteAppsSlide: View {
    let year: Int

    /// The people who make them, as on the website.
    private static let appleMakers = ["XiaoYuan151", "MagicBytes", "cosmii02", "Magnet Tile Man", "SillyProotSoda"]

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top)
            VStack(alignment: .leading, spacing: 4) {
                RecapFittedText(text: String(
                    localized: "New apps in \(String(year))",
                    comment: "The placeholder is a year."
                ), size: 46, lineHeight: 1.06, isDisplay: true)
                    .foregroundStyle(RecapPalette.pink)
                    .recapRise()
                RecapFittedText(text: String(localized: "Made by people from the community."), size: 19, lineHeight: 1.4)
                    .foregroundStyle(RecapPalette.plum)
                    .recapRise(0.25)
            }
            .frame(width: 368, alignment: .leading)
            .recapPlaced(.topLeading, x: 32, y: 84)
            VStack(spacing: 10) {
                desktop.card(height: 216)
                HStack(spacing: 14) {
                    chibi("ios", width: 122)
                    maker(String(localized: "iPhone, Apple TV and Apple Watch"), Self.appleMakers.formatted(.list(type: .and)))
                }
                .padding(.horizontal, 14)
                .card(height: 132)
                HStack(spacing: 14) {
                    maker(String(localized: "Discord bot"), "Mr Auto")
                    chibi("discord", width: 106)
                }
                .padding(.horizontal, 14)
                .card(height: 126)
            }
            .recapPlaced(.topLeading, x: 24, y: 176)
            RecapText(text: String(
                localized: "Chibi art by \("@broom1216")",
                comment: "Karaoke Recap: a picture credit. The placeholder is an artist's name."
            ), size: 16, lineHeight: 1.375)
                .foregroundStyle(RecapPalette.control)
                .recapPlaced(.topTrailing, x: 24, y: 708)
        }
    }

    private var desktop: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom) {
                Spacer(minLength: 0)
                chibi("windows", width: 100)
                Spacer(minLength: 0)
                chibi("linux", width: 100)
                Spacer(minLength: 0)
                chibi("android", width: 108)
                Spacer(minLength: 0)
            }
            .frame(height: 130, alignment: .bottom)
            HStack(alignment: .top, spacing: 14) {
                maker(String(localized: "Windows, macOS, Linux and Android"), "Aferil", size: 18)
                maker(String(localized: "Native app for Linux"), "AverseMoon", size: 18).frame(width: 122)
            }
            .padding(.top, 8)
            .padding(.horizontal, 14)
        }
    }

    private func chibi(_ app: String, width: CGFloat) -> some View {
        RecapSitePicture(name: "app-\(app)", type: "png").frame(width: width).accessibilityHidden(true)
    }

    private func maker(_ app: String, _ people: String, size: CGFloat = 19) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            RecapText(text: app, size: size, lineHeight: 1.2).foregroundStyle(RecapPalette.plum)
            RecapText(text: people, size: 17, lineHeight: 1.3).foregroundStyle(RecapPalette.control)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private extension View {
    func card(height: CGFloat) -> some View {
        frame(width: 384, height: height)
            .background(RecapPalette.podiumNeuro)
            .overlay { Rectangle().strokeBorder(RecapPalette.pink, lineWidth: 2.5) }
    }
}
