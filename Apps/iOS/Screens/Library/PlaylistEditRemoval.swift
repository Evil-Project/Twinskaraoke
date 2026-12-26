import SwiftUI

/// The rows the playlist editor asks about before removing them.
///
/// Taken from the selection when the trash button is tapped, so the songs
/// named in the alert are the ones that go, whatever a write still in the
/// queue does to the list meanwhile.
struct PendingPlaylistEditRemoval {
    struct Row: Equatable {
        let id: UUID
        let title: String
    }

    /// Kept after the alert closes: it is still on screen, fading out, and
    /// would otherwise lose its text.
    private(set) var rows: [Row] = []
    var isPresented = false

    mutating func request(_ rows: [Row]) {
        guard !rows.isEmpty else { return }
        self.rows = rows
        isPresented = true
    }

    var title: String {
        rows.count == 1 ? String(localized: "Remove Song?") : String(localized: "Remove Songs?")
    }

    func message(playlistName: String) -> String {
        if rows.count == 1 {
            String(localized: "Are you sure you want to remove \(rows[0].title) from \(playlistName)?")
        } else {
            String(localized: "Are you sure you want to remove \(rows.count) songs from \(playlistName)?")
        }
    }
}

extension View {
    /// The editor's version of `playlistSongRemovalConfirmation`, for one or
    /// more songs. Opening it ticks; the removal itself plays `.dismiss`.
    func playlistEditRemovalConfirmation(
        _ pending: Binding<PendingPlaylistEditRemoval>,
        playlistName: String,
        onConfirm: @escaping (Set<UUID>) -> Void
    ) -> some View {
        let removal = pending.wrappedValue
        return alert(removal.title, isPresented: pending.isPresented) {
            Button("Remove", role: .destructive) {
                AppHaptic.dismiss.play()
                onConfirm(Set(removal.rows.map(\.id)))
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(verbatim: removal.message(playlistName: playlistName))
        }
    }
}
