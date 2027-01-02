import SwiftUI

struct RecapSiteStartScreen: View {
    let year: Int
    let play: () -> Void

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top, .bottom)
            RecapSiteLogos(size: 104, spacing: 20)
                .recapPlaced(.top, y: 96)
                .recapRise()
            VStack(spacing: 10) {
                RecapFittedText(text: "Neuro & Evil\nKaraoke Player", size: 50, lineHeight: 1.08, isDisplay: true)
                    .foregroundStyle(RecapPalette.pink)
                    .recapRise()
                RecapText(text: String(
                    localized: "\(String(year)) recap",
                    comment: "Title of the Karaoke Player's recap for everyone. The placeholder is a year."
                ), size: 32, lineHeight: 1.4)
                    .foregroundStyle(RecapPalette.plum)
                    .recapRise(0.25)
            }
            .multilineTextAlignment(.center)
            .frame(width: 368)
            .recapPlaced(.top, y: 238)
            VStack(spacing: -1) {
                HStack(alignment: .bottom, spacing: 10) {
                    RecapSprite(name: "neuro-dance1", scale: 0.95)
                    RecapSprite(name: "evil-dance4", scale: 0.95)
                }
                Button(action: play) {
                    HStack(spacing: 14) {
                        Image(systemName: "play.fill").font(.system(size: 24))
                        RecapText(text: String(localized: "Play"), size: 28)
                    }
                    .foregroundStyle(.white)
                    .frame(width: 368, height: 72)
                    .background(RecapPalette.pink)
                    .contentShape(.rect)
                }
                .buttonStyle(PressableButtonStyle(scale: 0.98, dim: 0.9, haptic: .commit))
                .accessibilityIdentifier("Recap.Play")
            }
            .recapPlaced(.bottom, y: 76)
            .recapRise(0.5)
        }
    }
}
