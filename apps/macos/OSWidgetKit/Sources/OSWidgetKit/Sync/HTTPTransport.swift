import Foundation

/// A status code and body returned by the server, plus its `Retry-After` when it sent one.
public struct HTTPResponse: Sendable, Hashable {
    public let status: Int
    public let body: Data
    /// The `Retry-After` header in seconds, when present and given in seconds.
    public let retryAfter: TimeInterval?

    public init(status: Int, body: Data = Data(), retryAfter: TimeInterval? = nil) {
        self.status = status
        self.body = body
        self.retryAfter = retryAfter
    }

    /// Reads a `Retry-After` value given in seconds (`"120"`). The HTTP-date form and anything else
    /// unreadable give `nil`.
    public static func parseRetryAfter(_ value: String?) -> TimeInterval? {
        guard let value, let seconds = Int(value.trimmingCharacters(in: .whitespaces)), seconds >= 0 else { return nil }
        return TimeInterval(seconds)
    }
}

/// Sends one HTTP request. A thrown error means no response arrived (network error, timeout); any
/// response, whatever its status, is returned. Tests replace the real transport with a fake.
public protocol HTTPTransport: Sendable {
    func send(_ request: URLRequest) async throws -> HTTPResponse
}

/// The transport the app uses.
public struct URLSessionTransport: HTTPTransport {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func send(_ request: URLRequest) async throws -> HTTPResponse {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        let retryAfter = HTTPResponse.parseRetryAfter(http.value(forHTTPHeaderField: "Retry-After"))
        return HTTPResponse(status: http.statusCode, body: data, retryAfter: retryAfter)
    }
}
