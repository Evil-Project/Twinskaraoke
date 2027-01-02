import SwiftUI

/// The recap's own colours, from the website's recap page.
///
/// The recap is one fixed artwork that looks the same on the website, in its
/// shared video and here, so it doesn't follow the app's theme. Everything
/// that leads to it (Home card, avatar dot, Account row) does.
enum RecapPalette {
    static let paper = Color(recapHex: 0xFAEEE5)
    static let introPaper = Color(recapHex: 0xFBF3EA)
    static let card = Color(recapHex: 0xFDFDFD)
    static let pink = Color(recapHex: 0xC4236B)
    static let plum = Color(recapHex: 0x5A1238)
    static let control = Color(recapHex: 0xA81A58)
    static let blush = Color(recapHex: 0xFFE6EF)
    static let outline = Color(recapHex: 0xD6307C)
    static let night = Color(recapHex: 0x6B1440)
    static let nightText = Color(recapHex: 0xFFC4D9)
    static let nightBar = Color(recapHex: 0xA34C78)
    static let nightPeak = Color(recapHex: 0xFF7FB2)
    static let nightLedge = Color(recapHex: 0xA07BA0)
    static let share = Color(recapHex: 0xF0559A)
    static let window = Color(recapHex: 0xFFB3CB)
    static let ledge = Color(recapHex: 0xD6BCF0)
    static let rose = Color(recapHex: 0xF79ABB)
    static let star = Color(recapHex: 0xE8A400)
    static let missed = Color(recapHex: 0xD0B4EE)
    static let emptyDay = Color(recapHex: 0xF3DDD9)
    static let podiumNeuro = Color(recapHex: 0xFFF6E9)
    static let podiumDuet = Color(recapHex: 0xFFD3E2)
    static let podiumOther = Color(recapHex: 0xD9C2F5)
    static let barMuted = Color(recapHex: 0xF3B9CD)
    static let radioBar = Color(recapHex: 0xFF7FAE)
    static let radioPeak = Color(recapHex: 0xFFD45C)
    static let videoFrame = Color(recapHex: 0x3A0A24)
    static let recordGroove = Color(recapHex: 0x8E2A5C)
    static let stamp = Color(recapHex: 0xD1002B)
    /// Vedal and the guests.
    static let vedal = Color(recapHex: 0x2FA84F)
    static let guest = Color(recapHex: 0xFF9F1C)
    static let vedalBubble = Color(recapHex: 0xE6F7DC)
    static let guestBubble = Color(recapHex: 0xFFEFD2)
    /// The website's Neuro, Evil and Smocus theme colours.
    static let neuro = Color(recapHex: 0x00B8D4)
    static let evil = Color(recapHex: 0xFF0066)
    static let both = Color(recapHex: 0x9D5CFF)
}

private extension Color {
    init(recapHex value: UInt32) {
        self.init(
            .sRGB,
            red: Double((value >> 16) & 255) / 255,
            green: Double((value >> 8) & 255) / 255,
            blue: Double(value & 255) / 255
        )
    }
}
