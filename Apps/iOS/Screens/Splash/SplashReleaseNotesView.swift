import SwiftUI

/// Every headline is always shown. Only an entry's detail lines fold, behind
/// that entry's own chevron.
///
/// The view used to fold the whole changelog behind one "Show full changelog"
/// button, and the folded state drew only the first headline of each section.
struct SplashReleaseNotesView: View {
    let notes: SplashReleaseNotes
    let title: String?
    let version: String?
    let build: String?

    var body: some View {
        LazyVStack(alignment: .leading, spacing: AM.Spacing.l) {
            if let title, !title.isEmpty {
                Text(title).font(AM.Font.screenTitle).accessibilityAddTraits(.isHeader)
            } else {
                Text("What’s new").font(AM.Font.screenTitle).accessibilityAddTraits(.isHeader)
            }
            if let build { Text("Build \(build)").font(.subheadline) }
            if !notes.watchOS.isEmpty {
                section(Text("watchOS \(notes.watchVersion)"), entries: notes.watchOS)
            }
            if !notes.iOS.isEmpty, let version {
                section(Text("iOS \(version)"), entries: notes.iOS)
            }
            if !notes.general.isEmpty {
                section(Text("General"), entries: notes.general)
            }
        }
        .frame(maxWidth: 680, alignment: .leading)
        .padding(AM.Spacing.xl)
        .frame(maxWidth: .infinity)
    }

    private func section(_ title: Text, entries: [SplashReleaseNotes.Entry]) -> some View {
        LazyVStack(alignment: .leading, spacing: AM.Spacing.s) {
            title.font(AM.Font.sectionHeader).accessibilityAddTraits(.isHeader)
            ForEach(entries.enumerated(), id: \.element.id) { offset, entry in
                SplashReleaseNoteRow(number: offset + 1, entry: entry)
            }
        }
    }
}
