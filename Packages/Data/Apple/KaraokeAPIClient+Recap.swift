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

nonisolated extension KaraokeAPIClient {
    /// The website's recap for everyone. Always on the global host: the China
    /// mirror doesn't have it. `v` is the UTC hour, which is how long the file
    /// may be cached. It is a public file, so no session goes with it.
    static func siteRecapRequest(now: Date = .now) -> URLRequest? {
        let hour = Int(now.timeIntervalSince1970 / 3600)
        let parts = Calendar.gmt.dateComponents([.year, .month, .day, .hour], from: Date(timeIntervalSince1970: Double(hour) * 3600))
        guard let year = parts.year, let month = parts.month, let day = parts.day, let clock = parts.hour else { return nil }
        let version = year * 1_000_000 + month * 10000 + day * 100 + clock
        guard let url = URL(string: "https://storage.neurokaraoke.com/image/recap/site-2026.json?v=\(version)") else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        return request
    }

    static func siteRecap() async throws -> KaraokeSiteRecap? {
        guard let request = siteRecapRequest() else { throw APIError.invalidURL }
        do {
            return try await JSONDecoder().decode(KaraokeSiteRecap.self, from: data(for: request))
        } catch APIError.httpStatus(404) {
            return nil
        }
    }
}

private nonisolated extension Calendar {
    static var gmt: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }
}
