import Foundation

struct DiscordOAuthService {
    enum Failure: Error {
        case http(Int)
        case parse
    }

    struct Profile {
        let id: String
        let username: String
        let avatar: String?
    }

    let requestData: @MainActor (URLRequest) async throws -> (Data, URLResponse)

    func exchange(code: String, verifier: String) async throws -> String {
        guard let url = URL(string: "https://discord.com/api/oauth2/token") else { throw Failure.parse }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var form = URLComponents()
        form.queryItems = [
            .init(name: "client_id", value: DiscordOAuth.clientID),
            .init(name: "grant_type", value: "authorization_code"),
            .init(name: "code", value: code),
            .init(name: "redirect_uri", value: DiscordOAuth.redirectURI),
            .init(name: "code_verifier", value: verifier),
        ]
        // A literal plus in a query is a space in a form body.
        request.httpBody = form.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B").data(using: .utf8)
        let data = try await send(request)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let token = json["access_token"] as? String, !token.isEmpty else { throw Failure.parse }
        return token
    }

    func sessionToken(for discordToken: String) async throws -> String {
        guard let url = URL(string: "\(StorageHost.idk)/api/auth/discord-token") else { throw Failure.parse }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["accessToken": discordToken])
        let data = try await send(request)
        guard let token = SessionTokenParser.exchangedToken(from: data) else { throw Failure.parse }
        return token
    }

    func profile(for token: String) async throws -> Profile {
        guard let url = URL(string: "https://discord.com/api/users/@me") else { throw Failure.parse }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let data = try await send(request)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw Failure.parse
        }
        let id = json["id"] as? String ?? ""
        let name = json["global_name"] as? String ?? json["username"] as? String ?? ""
        let avatarID = json["avatar"] as? String
        return Profile(
            id: id,
            username: name,
            avatar: avatarID.map { "https://cdn.discordapp.com/avatars/\(id)/\($0).png" }
        )
    }

    private func send(_ request: URLRequest) async throws -> Data {
        var request = request
        request.timeoutInterval = 15
        let (data, response) = try await requestData(request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw Failure.http(status) }
        return data
    }
}
