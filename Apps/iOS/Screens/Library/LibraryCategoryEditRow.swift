import SwiftUI

/// A category in the Library editor: `LibraryRow`'s icon and title, without
/// the chevron, since a row being edited doesn't navigate.
struct LibraryCategoryEditRow: View {
    let category: LibraryCategory
    /// Matches `LibraryRow`'s icon column, so the list doesn't shift when
    /// editing starts.
    @ScaledMetric(relativeTo: .title2) private var iconWidth: CGFloat = 30

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: category.systemImage)
                .font(.title2)
                .foregroundStyle(Color.appAccent)
                .frame(width: iconWidth)
                .accessibilityHidden(true)

            Text(verbatim: category.title)
                .font(AM.Font.rowTitle)
                .fontWeight(.semibold)
                .foregroundStyle(.primary)
        }
        .frame(minHeight: 52)
        .accessibilityElement(children: .combine)
    }
}
