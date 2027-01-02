import SwiftUI

/// Marks the account button while a new recap waits in Account. The ring in
/// the background's colour keeps it apart from the avatar.
struct RecapAccountDot: View {
    var body: some View {
        if RecapAnnouncements.shared.showsAccountDot {
            Circle()
                .fill(Color.appAccent)
                .frame(width: 9, height: 9)
                .padding(2)
                .background(Color.appBackground, in: .circle)
                .accessibilityHidden(true)
        }
    }
}
