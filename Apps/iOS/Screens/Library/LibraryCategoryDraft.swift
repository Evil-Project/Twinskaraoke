/// A category as the Library editor holds it until Done.
struct LibraryCategoryDraft: Identifiable, Equatable {
    let category: LibraryCategory
    var isShown: Bool

    var id: LibraryCategory.ID {
        category.id
    }
}
