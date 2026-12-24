import SwiftUI

/// Full-screen Home recovery for Mac and TV when neither shelf has songs.
struct HomeFeedStatus: View {
    let isLoading: Bool
    let error: String?
    let retry: () -> Void

    var body: some View {
        if isLoading {
            ProgressView("Loading Home")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ContentUnavailableView {
                if error != nil {
                    Label("Couldn't load Home", systemImage: "exclamationmark.icloud")
                } else {
                    Label("No songs yet", systemImage: "music.note.list")
                }
            } description: {
                if let error {
                    Text(verbatim: error)
                } else {
                    Text("Trending songs will appear here.")
                }
            } actions: {
                Button("Refresh", systemImage: "arrow.clockwise", action: retry)
                    .buttonStyle(.borderedProminent)
            }
        }
    }
}
