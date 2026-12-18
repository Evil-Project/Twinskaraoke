import Foundation
import Observation

/// The order of Library's categories and which of them are hidden, as Apple
/// Music's Library > Edit keeps them.
///
/// One list per device, not per account: it is how this person likes the
/// screen laid out, not account data.
@MainActor
@Observable
final class LibraryCategoriesStore {
    static let shared = LibraryCategoriesStore(
        // UI tests start from the default list on every launch instead of
        // inheriting whatever the previous test left in the simulator.
        defaults: AppRuntime.isUITestMode ? nil : .standard
    )
    static let storageKey = "nk.libraryCategories.v1"

    /// Every category, hidden ones included, in the order the user chose.
    private(set) var order: [LibraryCategory] = LibraryCategory.allCases
    private(set) var hidden: Set<LibraryCategory> = []
    @ObservationIgnored private let defaults: UserDefaults?

    init(defaults: UserDefaults?) {
        self.defaults = defaults
        load()
    }

    /// The rows Library draws.
    var visibleCategories: [LibraryCategory] {
        order.filter { !hidden.contains($0) }
    }

    /// Saves an edited list. A category missing from `order` keeps a place at
    /// the end, so a partial list can't make one unreachable.
    func update(order newOrder: [LibraryCategory], hidden newHidden: Set<LibraryCategory>) {
        let normalized = Self.normalized(order: newOrder.map(\.rawValue), hidden: newHidden.map(\.rawValue))
        guard normalized.order != order || normalized.hidden != hidden else { return }
        order = normalized.order
        hidden = normalized.hidden
        save()
    }

    /// Saves an editor's changes on top of what was saved since it opened
    /// from `baseOrder` and `baseHidden` (another window on iPad may have
    /// saved meanwhile). Only the categories it showed or hid change, and
    /// the order changes only if it reordered. When both windows reordered,
    /// this editor's order replaces the other's: moves aren't merged.
    func update(
        order newOrder: [LibraryCategory],
        hidden newHidden: Set<LibraryCategory>,
        editedFrom baseOrder: [LibraryCategory],
        hidden baseHidden: Set<LibraryCategory>
    ) {
        let toggled = newHidden.symmetricDifference(baseHidden)
        let mergedHidden = hidden.subtracting(toggled).union(newHidden.intersection(toggled))
        update(order: newOrder == baseOrder ? order : newOrder, hidden: mergedHidden)
    }

    /// Drops unknown and repeated raw values (a case removed in a later
    /// release, a hand-edited default), then appends every category the
    /// stored order doesn't mention, shown even if `hidden` names it.
    static func normalized(
        order: [String],
        hidden: [String]
    ) -> (order: [LibraryCategory], hidden: Set<LibraryCategory>) {
        var seen: Set<LibraryCategory> = []
        var result: [LibraryCategory] = []
        for raw in order {
            guard let category = LibraryCategory(rawValue: raw), seen.insert(category).inserted else { continue }
            result.append(category)
        }
        result += LibraryCategory.allCases.filter { !seen.contains($0) }
        let hiddenCategories = Set(hidden.compactMap(LibraryCategory.init(rawValue:))).intersection(seen)
        return (result, hiddenCategories)
    }

    private nonisolated struct Stored: Codable {
        var order: [String]
        var hidden: [String]
    }

    private func load() {
        guard let defaults, defaults.object(forKey: Self.storageKey) != nil else { return }
        guard let data = defaults.data(forKey: Self.storageKey),
              let stored = try? JSONDecoder().decode(Stored.self, from: data)
        else {
            // Clear it, so the default list isn't silently re-derived from a
            // value that can't be read on every launch.
            DebugLogger.log("Library category list couldn't be read; using the default list", category: .cache)
            defaults.removeObject(forKey: Self.storageKey)
            return
        }
        let normalized = Self.normalized(order: stored.order, hidden: stored.hidden)
        order = normalized.order
        hidden = normalized.hidden
    }

    private func save() {
        guard let defaults else { return }
        if order == LibraryCategory.allCases, hidden.isEmpty {
            defaults.removeObject(forKey: Self.storageKey)
        } else if let data = try? JSONEncoder().encode(
            Stored(order: order.map(\.rawValue), hidden: hidden.map(\.rawValue).sorted())
        ) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
