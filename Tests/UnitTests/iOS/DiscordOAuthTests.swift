import Foundation
import Testing
@testable import Twinskaraoke

@MainActor
struct DiscordOAuthTests {
    @Test func authorizationAndExchangeShareRedirect() async throws {
        let login = try #require(DiscordOAuth())
        let authorization = try #require(URLComponents(url: login.authorizationURL, resolvingAgainstBaseURL: false))
        let items = try #require(authorization.queryItems)
        #expect(items.contains(URLQueryItem(name: "redirect_uri", value: "twinskaraoke://auth")))
        #expect(items.contains(URLQueryItem(name: "code_challenge_method", value: "S256")))
        let state = try #require(items.first { $0.name == "state" }?.value)
        let url = try #require(URL(string: "twinskaraoke://auth?state=\(state)&code=a%2Bb%26c"))
        let code = try #require(login.code(from: url))
        #expect(code == "a+b&c")
        let service = DiscordOAuthService { request in
            let body = try #require(request.httpBody)
            let encoded = try #require(String(data: body, encoding: .utf8))
            let fields = try #require(URLComponents(string: "?" + encoded)?.queryItems)
            #expect(fields.contains(URLQueryItem(name: "redirect_uri", value: "twinskaraoke://auth")))
            #expect(fields.contains(URLQueryItem(name: "code", value: code)))
            #expect(!encoded.contains("+"))
            #expect(fields.contains(URLQueryItem(name: "code_verifier", value: login.verifier)))
            let endpoint = try #require(request.url)
            let response = try #require(HTTPURLResponse(url: endpoint, statusCode: 200, httpVersion: nil, headerFields: nil))
            return (Data(#"{"access_token":"test-token"}"#.utf8), response)
        }
        let token = try await service.exchange(code: code, verifier: login.verifier)
        #expect(token == "test-token")
    }

    @Test(arguments: [
        "neurokaraoke://auth", "twinskaraoke://search", "twinskaraoke://auth/extra",
        "twinskaraoke://user@auth", "twinskaraoke://auth:42",
    ])
    func rejectsOtherRoutes(route: String) throws {
        let login = try #require(DiscordOAuth())
        let url = try #require(URL(string: "\(route)?state=\(login.state)&code=ok"))
        #expect(login.code(from: url) == nil)
    }

    @Test func rejectsAmbiguousOrMissingFields() throws {
        let login = try #require(DiscordOAuth())
        let state = "state=\(login.state)"
        for query in [
            "code=ok", "state=wrong&code=ok", state, "\(state)&code=",
            "\(state)&code=a&code=b", "\(state)&\(state)&code=a", "\(state)&code=a&error=denied",
        ] {
            let url = try #require(URL(string: "twinskaraoke://auth?\(query)"))
            #expect(login.code(from: url) == nil)
        }
    }

    @Test func sessionClaimsRequireBothIDAndName() throws {
        let prefix = "http://schemas.xmlsoap.org/ws/2005/05/identity/claims/"
        let fields = [prefix + "nameidentifier": "42", prefix + "name": "Example", "urn:discord:avatar": ""]
        let payload = try JSONSerialization.data(withJSONObject: fields).base64EncodedString()
        let claims = try #require(SessionTokenParser.parseJWT("header.\(payload).signature"))
        #expect(claims.id == "42")
        #expect(claims.username == "Example")
        #expect(claims.avatar == nil)
        let incomplete = try JSONSerialization.data(withJSONObject: [prefix + "name": "Example"]).base64EncodedString()
        #expect(SessionTokenParser.parseJWT("header.\(incomplete).signature") == nil)
    }

    @Test func sessionAndProfileUseSeparateCredentials() async throws {
        let service = DiscordOAuthService { request in
            let url = try #require(request.url)
            let response = try #require(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil))
            if request.httpMethod == "POST" {
                #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
                let body = try #require(request.httpBody)
                #expect(try JSONDecoder().decode([String: String].self, from: body) == ["accessToken": "discord-token"])
                return (Data(#"{"token":"session-token"}"#.utf8), response)
            }
            #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer discord-token")
            return (Data(#"{"id":"42","global_name":"Example","username":"handle"}"#.utf8), response)
        }
        let token = try await service.sessionToken(for: "discord-token")
        #expect(token == "session-token")
        let profile = try await service.profile(for: "discord-token")
        #expect(profile.username == "Example")
        #expect(profile.id == "42")
    }
}
