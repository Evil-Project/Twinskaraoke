import Foundation

nonisolated struct APIRequestRetryPolicy {
    static let maxAttempts = 3
    private let canRetry: Bool

    init(request: URLRequest, allowsRetry: Bool, retriesNonIdempotentRequest: Bool) {
        canRetry = allowsRetry && (retriesNonIdempotentRequest || Self.isIdempotent(request))
    }

    func delay(for response: HTTPURLResponse, attempt: Int) -> Duration? {
        guard canRetry, attempt < Self.maxAttempts - 1, Self.shouldRetry(statusCode: response.statusCode) else { return nil }
        if response.statusCode == 429, let seconds = Self.retryAfterInterval(from: response) {
            return .seconds(seconds)
        }
        return Self.backoffDelay(attempt: attempt)
    }

    func delay(for error: URLError, attempt: Int) -> Duration? {
        guard canRetry, attempt < Self.maxAttempts - 1, Self.shouldRetry(urlError: error) else { return nil }
        return Self.backoffDelay(attempt: attempt)
    }

    private static func isIdempotent(_ request: URLRequest) -> Bool {
        guard let method = request.httpMethod?.uppercased() else { return true }
        return method == "GET" || method == "HEAD" || method == "PUT" || method == "DELETE"
    }

    // Exponential backoff with up to half a base delay of random jitter so
    // concurrent retrying clients don't stay in lockstep.
    private static func backoffDelay(attempt: Int) -> Duration {
        let baseDelay: Duration = .milliseconds(500)
        return baseDelay * Double(1 << attempt) + baseDelay * Double.random(in: 0 ... 0.5)
    }

    // Retry-After may be delta-seconds or an HTTP-date. The parsed value is
    // clamped so an absurd header can't park the retry for hours at the call
    // site.
    private static let maxRetryAfterInterval: TimeInterval = 300

    private static func retryAfterInterval(from response: HTTPURLResponse) -> TimeInterval? {
        guard let value = response.value(forHTTPHeaderField: "Retry-After")?
            .trimmingCharacters(in: .whitespaces)
        else { return nil }
        if let seconds = TimeInterval(value), seconds >= 0 {
            return min(seconds, maxRetryAfterInterval)
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        guard let date = formatter.date(from: value) else { return nil }
        return min(max(0, date.timeIntervalSinceNow), maxRetryAfterInterval)
    }

    private static func shouldRetry(statusCode: Int) -> Bool {
        return statusCode == 408 ||
            statusCode == 429 ||
            ((500..<600).contains(statusCode) && statusCode != 501)
    }

    private static func shouldRetry(urlError: URLError) -> Bool {
        switch urlError.code {
        case .timedOut,
             .cannotConnectToHost,
             .networkConnectionLost,
             .resourceUnavailable,
             .badServerResponse:
            return true
        default:
            return false
        }
    }
}
