import Foundation
import Testing
@testable import Twinskaraoke

struct APIRequestRetryPolicyTests {
    @Test(arguments: ["GET", "HEAD", "PUT", "DELETE", "POST", "PATCH"])
    func respectsMethodAndOverrides(method: String) throws {
        var request = try URLRequest(url: #require(URL(string: "https://example.invalid")))
        request.httpMethod = method
        let policy = APIRequestRetryPolicy(request: request, allowsRetry: true, retriesNonIdempotentRequest: false)
        let retryable = ["GET", "HEAD", "PUT", "DELETE"].contains(method)
        let timeout = URLError(.timedOut)
        #expect((policy.delay(for: timeout, attempt: 0) != nil) == retryable)
        let disabled = APIRequestRetryPolicy(request: request, allowsRetry: false, retriesNonIdempotentRequest: true)
        #expect(disabled.delay(for: timeout, attempt: 0) == nil)
        let enabled = APIRequestRetryPolicy(request: request, allowsRetry: true, retriesNonIdempotentRequest: true)
        #expect(enabled.delay(for: timeout, attempt: 1) != nil)
        #expect(enabled.delay(for: timeout, attempt: 2) == nil)
        #expect(enabled.delay(for: URLError(.cancelled), attempt: 0) == nil)
    }

    @Test func capsRateLimitDelayAndRejectsPermanentErrors() throws {
        let url = try #require(URL(string: "https://example.invalid"))
        let policy = APIRequestRetryPolicy(request: URLRequest(url: url), allowsRetry: true, retriesNonIdempotentRequest: false)
        let limited = try #require(HTTPURLResponse(url: url, statusCode: 429, httpVersion: nil, headerFields: ["Retry-After": "900"]))
        #expect(policy.delay(for: limited, attempt: 0) == .seconds(300))
        #expect(policy.delay(for: limited, attempt: 2) == nil)
        for status in [401, 404, 501] {
            let response = try #require(HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil))
            #expect(policy.delay(for: response, attempt: 0) == nil)
        }
    }
}
