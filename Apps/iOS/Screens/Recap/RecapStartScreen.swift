import SwiftUI

struct RecapStartScreen: View {
    let recap: KaraokeRecap
    let play: () -> Void

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top, .blue, .bottom)
            VStack(spacing: 0) {
                RecapLogo(width: 257).recapRise()
                RecapAvatar(url: recap.avatarUrl, size: 112)
                    .padding(.top, 26)
                    .recapRise(0.25)
                VStack(spacing: 0) {
                    RecapText(text: recap.username, size: 26, lineHeight: 1.3, isDisplay: true)
                        .foregroundStyle(RecapPalette.plum)
                        .lineLimit(1)
                    RecapFittedText(text: String(localized: "Your recap\nis ready!"), size: 46, lineHeight: 1.08, isDisplay: true)
                        .foregroundStyle(RecapPalette.pink)
                }
                .multilineTextAlignment(.center)
                .padding(.top, 12)
                .recapRise(0.25)
            }
            .frame(width: 368)
            .recapPlaced(.top, y: 92)

            VStack(spacing: -1) {
                HStack(alignment: .bottom, spacing: 14) {
                    RecapSprite(name: "neuro-dance1", scale: 0.95)
                    RecapSprite(name: "evil-dance4", scale: 0.95)
                }
                Button(action: play) {
                    HStack(spacing: 14) {
                        Image(systemName: "play.fill").font(.system(size: 24))
                        RecapText(text: String(localized: "Play my recap"), size: 28)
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
