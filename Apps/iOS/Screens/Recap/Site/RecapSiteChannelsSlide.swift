import SwiftUI

/// The three archive channels that were taken down, as a bombing run.
struct RecapSiteChannelsSlide: View {
    let recap: KaraokeSiteRecap

    /// When everything has come to rest.
    private static let end: TimeInterval = 5

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top)
            HStack(spacing: 8) {
                Image(systemName: "trophy.fill").font(.system(size: 16))
                RecapText(text: String(localized: "Achievement unlocked"), size: 17)
            }
            .foregroundStyle(RecapPalette.radioPeak)
            .padding(.init(top: 5, leading: 9, bottom: 5, trailing: 13))
            .background(RecapPalette.plum)
            .recapPlaced(.topLeading, x: 32, y: 80)
            .recapRise()
            RecapFittedText(text: String(
                localized: "Our 3 karaoke archive\nYouTube channels got nuked",
                comment: "Karaoke Recap, a joke: YouTube took the channels down."
            ), size: 26, lineHeight: 1.1, isDisplay: true)
                .foregroundStyle(RecapPalette.pink)
                .frame(width: 368, alignment: .leading)
                .recapPlaced(.topLeading, x: 32, y: 119)
                .recapRise()
            RecapClock(end: Self.end, still: Self.end) { elapsed in
                ZStack {
                    RecapBombing(elapsed: elapsed)
                    stillUp.opacity(rise(at: elapsed)).offset(y: 22 * (1 - rise(at: elapsed)))
                }
            }
            .recapRise(0.25)
            RecapSiteCredit(
                faces: [.init(id: "flashfire8", url: recap.avatars["flashfire8"])],
                text: String(localized: "\("Flashfire") kept the videos alive.", comment: "Karaoke Recap credits. The placeholder is a person's name."),
                names: ["Flashfire"]
            )
        }
    }

    private func rise(at elapsed: TimeInterval) -> Double {
        UnitCurve.easeOut.value(at: min(1, max(0, (elapsed - 4.3) / 0.6)))
    }

    private var stillUp: some View {
        ZStack {
            RecapFittedText(text: String(
                localized: "\(recap.karaokeVideoCount.formatted()) karaoke videos still up",
                comment: "Karaoke Recap: how many videos can still be watched."
            ), size: 27, lineHeight: 1.2)
                .foregroundStyle(RecapPalette.pink)
                .frame(width: 368, alignment: .leading)
                .recapPlaced(.topLeading, x: 32, y: 398)
            RecapFilm(urls: recap.videoThumbnails, isReversed: false).recapPlaced(.topLeading, y: 442)
            RecapFilm(urls: Array(recap.videoThumbnails.dropFirst(6) + recap.videoThumbnails.prefix(6)), isReversed: true)
                .recapPlaced(.topLeading, y: 528)
        }
    }
}

/// Evil flies over and drops one bomb on each channel. Everything is worked
/// out from the time, so it pauses with the story.
private struct RecapBombing: View {
    let elapsed: TimeInterval

    private static let channelX = [84.0, 216, 348]
    private static let stampDegrees = [-14.0, 9, -8]
    private static let fall = UnitCurve.bezier(startControlPoint: .init(x: 0.5, y: 0), endControlPoint: .init(x: 1, y: 0.7))

    /// The jet takes off at 0.3 s, crosses in 3.6 s and drops each bomb right
    /// over its channel; it falls for 0.45 s.
    private static func hit(_ channel: Int) -> TimeInterval {
        0.3 + (460 - (channelX[channel] - 324)) / 920 * 3.6 + 0.45
    }

    var body: some View {
        ZStack {
            ForEach(0 ..< 3, id: \.self) { index in
                channel(index).recapPlaced(.topLeading, x: Self.channelX[index] - 52, y: 270)
            }
            ForEach(0 ..< 3, id: \.self) { index in
                let time = elapsed - Self.hit(index)
                if time > -0.45, time < 0 {
                    RecapSprite(name: "bomb-evil", scale: 0.72)
                        .offset(y: 96 * Self.fall.value(at: (time + 0.45) / 0.45))
                        .recapPlaced(.topLeading, x: Self.channelX[index] - 20, y: 212)
                }
                // Kept in place from the start, so its frames have loaded.
                RecapSpriteFrame(name: "explosion", index: Int(time / 0.047))
                    .opacity(time >= 0 && time < 0.893 ? 1 : 0)
                    .recapPlaced(.topLeading, x: max(0, Self.channelX[index] - 150), y: 244)
                    .offset(x: min(0, Self.channelX[index] - 150))
            }
            if elapsed < 3.9 {
                RecapSprite(name: "evil-jet", scale: 0.42)
                    .recapPlaced(.topLeading, x: 235, y: 180)
                    .offset(x: 460 - 920 * min(1, max(0, (elapsed - 0.3) / 3.6)))
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("The NeuroKaraoke, EvilKaraoke and TwinsKaraoke channels, each stamped “Nuked”"))
        .accessibilityAddTraits(.isImage)
    }

    private func channel(_ index: Int) -> some View {
        let time = elapsed - Self.hit(index)
        let shake = time > 0 && time < 0.4 ? sin(time / 0.4 * 3 * .pi) : 0
        let stamp = min(1, max(0, (time - 0.2) / 0.25))
        return VStack(spacing: 8) {
            RecapSitePicture(name: "site-logo-\(RecapSiteLogos.names[index])").frame(width: 54, height: 54)
            RecapPalette.emptyDay.frame(width: 60, height: 7)
            RecapPalette.emptyDay.frame(width: 40, height: 7)
        }
        .frame(width: 104, height: 112)
        .background(RecapPalette.podiumNeuro)
        .overlay { Rectangle().strokeBorder(RecapPalette.pink, lineWidth: 2.5) }
        .overlay {
            RecapFittedText(text: String(
                localized: "NUKED",
                comment: "Karaoke Recap, a joke: a stamp on channels that YouTube took down. Keep it very short."
            ), size: 22)
                .foregroundStyle(RecapPalette.stamp)
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(RecapPalette.podiumNeuro)
                .overlay { Rectangle().strokeBorder(RecapPalette.stamp, lineWidth: 3) }
                .frame(width: 130)
                .rotationEffect(.degrees(Self.stampDegrees[index]))
                .scaleEffect(2.4 - 1.4 * stamp)
                .opacity(stamp)
        }
        .rotationEffect(.degrees(3 * shake))
        .offset(x: 5 * shake, y: -2 * shake)
    }
}

/// A row of pictures that goes round without a gap, as it is there twice.
private struct RecapFilm: View {
    let urls: [String]
    let isReversed: Bool

    var body: some View {
        RecapClock { elapsed in
            let part = (elapsed / 16).truncatingRemainder(dividingBy: 1)
            row.offset(x: -120 * Double(urls.count) * (isReversed ? 1 - part : part))
        }
        .frame(width: RecapCard.size.width, height: 78, alignment: .topLeading)
        .clipped()
        .accessibilityHidden(true)
    }

    private var row: some View {
        HStack(spacing: 8) {
            ForEach((urls + urls).enumerated(), id: \.offset) { _, url in
                RecapRemotePicture(url: url).frame(width: 112, height: 84)
            }
        }
        .fixedSize()
    }
}
