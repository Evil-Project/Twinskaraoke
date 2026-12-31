import SwiftUI

struct RecapTeamSlide: View {
    let story: RecapStory

    var body: some View {
        ZStack {
            RecapPaper()
            RecapLines(.top, .middle, .pink)
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 0) {
                    RecapFittedText(text: String(localized: "You are on", comment: "Karaoke Recap: followed by a line with “Team Neuro”."),
                                    size: 46, lineHeight: 1.06, isDisplay: true)
                    RecapFittedText(text: String(localized: "Team \(story.teamName)", comment: "Karaoke Recap: a singer's name, such as Neuro, Evil or Twins."),
                                    size: story.teamName.count <= 14 ? 46 : 32, lineHeight: 1.06, isDisplay: true)
                }
                .foregroundStyle(RecapPalette.pink)
                .accessibilityElement(children: .combine)
                .recapRise()
                RecapText(
                    text: String(localized: "You spent \(story.teamLead) more minutes on \(story.recap.coverArtists.first?.name ?? "")’s covers than anyone else’s."),
                    size: 20, lineHeight: 1.4
                )
                .foregroundStyle(RecapPalette.plum)
                .recapRise(0.25)
            }
            .frame(width: 368, alignment: .leading)
            .recapPlaced(.topLeading, x: 32, y: 90)

            HStack(alignment: .bottom, spacing: 0) {
                let podiums = story.podiums
                ForEach(podiums) { podium in
                    RecapPodiumView(podium: podium, share: story.share(of: podium), others: story.otherArtists)
                        .recapRise(podium.kind == .other ? 0.8 : podium.sits ? 0.5 : 0.25)
                    if podium != podiums.last { Spacer(minLength: 0) }
                }
            }
            .frame(width: 384)
            .recapPlaced(.bottom, y: 98)
        }
    }
}
