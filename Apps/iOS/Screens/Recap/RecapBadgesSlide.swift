import SDWebImageSwiftUI
import SwiftUI

/// The badges unlocked that year: more than five hang on a wall, and up to
/// five show the rarest one big with the others below it.
struct RecapBadgesSlide: View {
    let badges: [KaraokeRecap.Badge]
    let year: Int

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top, .bottom)
            VStack(alignment: .leading, spacing: 10) {
                RecapFittedText(text: title, size: 58, lineHeight: 1.04, isDisplay: true)
                    .foregroundStyle(RecapPalette.pink)
                    .frame(width: 260, height: 121, alignment: .topLeading)
                    .recapRise()
                RecapText(text: subtitle, size: 20, lineHeight: 1.4)
                    .foregroundStyle(RecapPalette.plum)
                    .recapRise(0.25)
            }
            .frame(width: 368, alignment: .leading)
            .recapPlaced(.topLeading, x: 32, y: 92)

            if badges.count > 5 {
                wall
            } else if let rarest = badges.first {
                RecapRarestBadge(badge: rarest, isAlone: badges.count == 1)
                    .recapRise(0.25)
                HStack(spacing: 10) {
                    ForEach(badges.dropFirst().enumerated(), id: \.offset) { _, badge in
                        RecapBadgeImage(badge: badge).frame(maxWidth: 112).frame(height: 112)
                    }
                }
                .frame(width: 384)
                .recapPlaced(.top, y: 496)
                .recapRise(0.5)
            }
            RecapLedge(name: "neuro-wink-loop", scale: 0.88)
                .recapPlaced(.topTrailing, x: 26, y: 98)
                .recapRise(0.5)
        }
    }

    private var wall: some View {
        let wall = RecapBadgeWall(count: badges.count)
        return ZStack(alignment: .topLeading) {
            ForEach(zip(badges, wall.places).enumerated().map(\.self), id: \.offset) { _, entry in
                RecapBadgeImage(badge: entry.0)
                    .frame(width: wall.size, height: wall.size)
                    .rotationEffect(.degrees(entry.1.degrees))
                    .recapRise([0.25, 0.5, 0.8][entry.1.part - 1])
                    .offset(x: entry.1.x, y: entry.1.y)
            }
        }
        .frame(width: RecapCard.size.width, height: RecapCard.size.height, alignment: .topLeading)
    }

    private var title: String {
        badges.count == 1
            ? String(localized: "1 badge\nearned")
            : String(localized: "\(badges.count) badges\nearned")
    }

    private var subtitle: String {
        year == Calendar.current.component(.year, from: .now)
            ? String(localized: "Unlocked this year")
            : String(localized: "Unlocked in \(String(year))", comment: "Karaoke Recap, under the number of badges. The placeholder is a year.")
    }
}

private struct RecapRarestBadge: View {
    let badge: KaraokeRecap.Badge
    let isAlone: Bool

    var body: some View {
        let layout = isAlone ? AnyLayout(VStackLayout(spacing: 16)) : AnyLayout(HStackLayout(spacing: 16))
        layout {
            RecapBadgeImage(badge: badge)
                .frame(width: isAlone ? 230 : 186, height: isAlone ? 230 : 186)
                .accessibilityHidden(true)
            VStack(alignment: isAlone ? .center : .leading, spacing: 5) {
                if !isAlone { RecapText(text: String(localized: "Your rarest badge"), size: 17) }
                RecapText(text: badge.name, size: 28, lineHeight: 1.1)
                    .foregroundStyle(RecapPalette.pink)
                    .fixedSize(horizontal: false, vertical: true)
                if let stars = badge.stars {
                    HStack(spacing: 2) {
                        RecapText(text: rarity(stars: stars), size: 18).padding(.trailing, 5)
                        ForEach(0 ..< stars, id: \.self) { _ in
                            Image(systemName: "star.fill").font(.system(size: 14)).foregroundStyle(RecapPalette.star)
                        }
                    }
                }
                if let requirement = badge.requirement {
                    RecapText(text: requirement, size: 16, lineHeight: 1.3).fixedSize(horizontal: false, vertical: true)
                }
            }
            .multilineTextAlignment(isAlone ? .center : .leading)
        }
        .foregroundStyle(RecapPalette.plum)
        .frame(width: 384, height: isAlone ? 350 : 200, alignment: isAlone ? .center : .leading)
        .recapPlaced(.topLeading, x: 24, y: isAlone ? 250 : 268)
        .accessibilityElement(children: .combine)
    }

    private func rarity(stars: Int) -> String {
        switch stars {
        case 1: String(localized: "Common", comment: "How rare a badge is, 1 of 4.")
        case 2: String(localized: "Rare", comment: "How rare a badge is, 2 of 4.")
        case 3: String(localized: "Epic", comment: "How rare a badge is, 3 of 4.")
        default: String(localized: "Legendary", comment: "How rare a badge is, 4 of 4.")
        }
    }
}

private struct RecapBadgeImage: View {
    let badge: KaraokeRecap.Badge

    var body: some View {
        WebImage(url: badge.pictureURL, options: ImageCacheConfig.defaultOptions) { image in
            image.resizable().scaledToFit()
        } placeholder: {
            Circle()
                .fill(RecapPalette.blush)
                .strokeBorder(RecapPalette.pink, lineWidth: 2.5)
                .overlay {
                    Image(systemName: "medal.fill")
                        .resizable()
                        .scaledToFit()
                        .scaleEffect(0.45)
                        .foregroundStyle(RecapPalette.pink)
                }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: badge.name))
        .accessibilityAddTraits(.isImage)
    }
}
