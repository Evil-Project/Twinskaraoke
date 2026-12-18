import SwiftUI

/// Apple Music's Library > Edit: a checkmark on each category to show or hide
/// it, and a grip to drag it into place.
///
/// The grips are the system's — a `List` in `editMode == .active` with an
/// `onMove`, as in `PlaylistEditView` — so autoscroll, the lift and drop and
/// VoiceOver's reorder actions come for free. The checkmarks are toggles
/// (`LibraryCategoryToggleStyle` says why they aren't the list's selection).
/// The edits are a draft until Done, which saves only what changed in it, so
/// a second window's shown and hidden categories survive. If both windows
/// reorder, the order saved last wins.
struct LibraryCategoryEditor: View {
    let onDone: () -> Void

    private let store = LibraryCategoriesStore.shared
    @Environment(\.appReduceMotion) private var reduceMotion
    @State private var drafts: [LibraryCategoryDraft]
    // State, like `drafts`, so a rebuilt editor keeps the snapshot its drafts
    // started from instead of taking the store's newer values as its base.
    @State private var baseOrder: [LibraryCategory]
    @State private var baseHidden: Set<LibraryCategory>

    init(onDone: @escaping () -> Void) {
        self.onDone = onDone
        let store = LibraryCategoriesStore.shared
        _baseOrder = State(initialValue: store.order)
        _baseHidden = State(initialValue: store.hidden)
        _drafts = State(initialValue: store.order.map {
            LibraryCategoryDraft(category: $0, isShown: !store.hidden.contains($0))
        })
    }

    var body: some View {
        List {
            ForEach($drafts) { $draft in
                Toggle(isOn: $draft.isShown) {
                    LibraryCategoryEditRow(category: draft.category)
                }
                .toggleStyle(LibraryCategoryToggleStyle())
                .toggleHaptic(draft.isShown)
                .listRowBackground(Color.clear)
                .accessibilityIdentifier("LibraryEdit.row.\(draft.category.rawValue)")
            }
            .onMove { drafts.move(fromOffsets: $0, toOffset: $1) }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        // This view only exists while editing, so there is no inactive state.
        .environment(\.editMode, .constant(.active))
        .animation(reduceMotion ? nil : AppMotion.quick, value: drafts)
        .accessibilityIdentifier("LibraryEdit.list")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Done", action: done)
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("LibraryEdit.done")
            }
        }
    }

    private func done() {
        AppHaptic.commit.play()
        store.update(
            order: drafts.map(\.category),
            hidden: Set(drafts.filter { !$0.isShown }.map(\.category)),
            editedFrom: baseOrder,
            hidden: baseHidden
        )
        onDone()
    }
}
