import Foundation

nonisolated extension KaraokeAPIClient {
    static func userRecapRequest(
        readToken: () throws -> String? = CredentialStore.requestToken
    ) throws -> URLRequest {
        try request(path: "/api/user/recap", readToken: readToken)
    }

    /// The signed-in listener's latest recap, or nil when they have none yet
    /// (the server answers 404).
    static func userRecap() async throws -> KaraokeRecap? {
        do {
            let data = try await data(for: userRecapRequest())
            return try JSONDecoder().decode(KaraokeRecap.self, from: data)
        } catch APIError.httpStatus(404) {
            return nil
        }
    }
}
