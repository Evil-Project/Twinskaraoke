import SwiftUI

/// Keep available shelves first in the focus order during partial failures.
struct HomeFeedNotice: View {
    let isLoading: Bool
    let retry: () -> Void

    var body: some View {
        if isLoading {
            ProgressView("Refreshing…")
        } else {
            VStack(alignment: .leading) {
                Label(.homePartialLoad, systemImage: "exclamationmark.icloud")
                    .foregroundStyle(.secondary)
                Button("Try Again", systemImage: "arrow.clockwise", action: retry)
            }
        }
    }
}
