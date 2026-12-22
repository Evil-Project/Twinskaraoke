import CryptoKit
import Foundation
import Security

/// One browser sign-in attempt. Never reuse its state or verifier.
nonisolated struct DiscordOAuth {
    static let callbackScheme = "twinskaraoke"
    static let redirectURI = "\(callbackScheme)://auth"
    static let clientID = "1447802634621943850"

    let state: String
    let verifier: String
    let authorizationURL: URL

    init?() {
        guard let verifier = Self.randomValue(), let state = Self.randomValue(),
              var components = URLComponents(string: "https://discord.com/oauth2/authorize") else { return nil }
        let challenge = Self.base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))
        components.queryItems = [
            .init(name: "client_id", value: Self.clientID),
            .init(name: "redirect_uri", value: Self.redirectURI),
            .init(name: "response_type", value: "code"),
            .init(name: "scope", value: "identify"),
            .init(name: "code_challenge", value: challenge),
            .init(name: "code_challenge_method", value: "S256"),
            .init(name: "state", value: state),
        ]
        guard let url = components.url else { return nil }
        self.verifier = verifier
        self.state = state
        authorizationURL = url
    }

    func code(from callback: URL) -> String? {
        guard var components = URLComponents(url: callback, resolvingAgainstBaseURL: false),
              let items = components.queryItems else { return nil }
        components.query = nil
        let states = items.filter { $0.name == "state" }
        let codes = items.filter { $0.name == "code" }
        guard components.string == Self.redirectURI,
              !items.contains(where: { $0.name == "error" }),
              states.count == 1, states.first?.value == state,
              codes.count == 1, let code = codes.first?.value, !code.isEmpty else { return nil }
        return code
    }

    private static func randomValue() -> String? {
        var bytes = [UInt8](repeating: 0, count: 64)
        guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else { return nil }
        return base64URL(Data(bytes))
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
