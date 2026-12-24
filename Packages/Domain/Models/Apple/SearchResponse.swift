nonisolated struct SearchResponse: Codable, Sendable {
    let items: [Song]
    /// Every match on the server, not just this page. Optional because only
    /// the paged song search is known to send it.
    var totalCount: Int?
}
