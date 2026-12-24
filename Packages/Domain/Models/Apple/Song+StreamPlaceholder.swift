import Foundation

nonisolated extension Song {
    var isStreamPlaceholder: Bool {
        title.localizedCaseInsensitiveContains("Temporary Stream Audio")
    }
}

extension [Song] {
    /// Charts and library pages keep the original list when every upload is temporary.
    nonisolated func droppingStreamPlaceholdersIfPossible() -> [Song] {
        let filtered = filter { !$0.isStreamPlaceholder }
        return filtered.isEmpty ? self : filtered
    }
}
