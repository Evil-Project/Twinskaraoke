import Foundation

/// The artists behind the recap's pictures.
enum RecapCredits {
    static let introArt = "@lingyouzzz"
    static let shimeji = "@lunacy_420"

    static var line: String {
        String(localized: "Intro art: \(introArt) · Shimeji: \(shimeji)", comment: "Karaoke Recap credits. Both placeholders are artists' names.")
    }
}
