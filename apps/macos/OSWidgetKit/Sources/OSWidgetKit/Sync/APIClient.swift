import Foundation

/// Where the client endpoints live and the token to call them with.
public struct ServerCredentials: Sendable, Hashable {
    public let workerURL: URL
    public let clientToken: String

    public init(workerURL: URL, clientToken: String) {
        self.workerURL = workerURL
        self.clientToken = clientToken
    }
}

/// Why a call to the Worker failed.
public enum APIError: Error, Equatable, Sendable {
    /// The Worker URL or the device token is missing.
    case notConfigured
    /// No response arrived: network down, DNS, TLS, timeout.
    case network
    /// The server answered with a status this call does not accept.
    case status(Int)
    /// The response body is not what the API returns.
    case decoding
    /// The server answered 429 or 503 and said, with `Retry-After`, how many seconds to wait.
    case throttled(status: Int, retryAfter: TimeInterval)

    /// True for failures worth retrying soon: no response, a server error, a timeout or a rate limit.
    public var isTemporary: Bool {
        switch self {
        case .network, .throttled: true
        case .status(let code): code == 408 || code == 429 || code >= 500
        case .notConfigured, .decoding: false
        }
    }

    /// How long the server asked to wait, for a 429 or 503 that said so.
    public var retryAfter: TimeInterval? {
        if case .throttled(_, let seconds) = self { seconds } else { nil }
    }

    /// The status code the server answered with, if it answered.
    public var statusCode: Int? {
        switch self {
        case .status(let code), .throttled(let code, _): code
        case .notConfigured, .network, .decoding: nil
        }
    }

    /// True when the token is missing, wrong or of the wrong kind.
    public var isAuthFailure: Bool {
        self == .status(401) || self == .status(403)
    }
}

/// The client endpoints of the Worker (architecture §4.1).
///
/// The credentials are read on every call, so a token or URL changed in the settings applies to the
/// next request.
public struct APIClient: Sendable {
    public static let timeout: TimeInterval = 15
    /// The largest page `GET /events` serves.
    public static let eventPageSize = 100

    private let credentials: @Sendable () -> ServerCredentials?
    private let transport: any HTTPTransport

    public init(credentials: @escaping @Sendable () -> ServerCredentials?, transport: any HTTPTransport = URLSessionTransport()) {
        self.credentials = credentials
        self.transport = transport
    }

    /// True when a URL and a token are available.
    public var isConfigured: Bool {
        credentials() != nil
    }

    /// `GET /items`: every live item and the `seq` read before the list.
    public func getItems() async throws(APIError) -> ItemsResponse {
        let response = try await send(method: "GET", path: ["items"])
        guard response.status == 200 else { throw .status(response.status) }
        do {
            return try ServerJSON.makeDecoder().decode(ItemsResponse.self, from: response.body)
        } catch {
            throw .decoding
        }
    }

    /// `GET /events?since=&limit=`: events after `since`, oldest first. An event that cannot be read is
    /// skipped so one bad row never blocks the cursor.
    public func getEvents(since: Int64, limit: Int = eventPageSize) async throws(APIError) -> [ServerEvent] {
        let query = [URLQueryItem(name: "since", value: String(since)), URLQueryItem(name: "limit", value: String(limit))]
        let response = try await send(method: "GET", path: ["events"], query: query)
        guard response.status == 200 else { throw .status(response.status) }
        do {
            return try ServerJSON.makeDecoder().decode(LossyArray<ServerEvent>.self, from: response.body).elements
        } catch {
            throw .decoding
        }
    }

    /// `PATCH /items/{id}` with `{"read": read}`. Returns the status code, whatever it is, except a
    /// throttling answer with `Retry-After`, which throws.
    public func patchRead(id: String, read: Bool) async throws(APIError) -> Int {
        let body = Data(#"{"read":\#(read)}"#.utf8)
        return try await send(method: "PATCH", path: ["items", id], body: body).status
    }

    /// `DELETE /items/{id}`. Returns the status code, whatever it is, except a throttling answer with
    /// `Retry-After`, which throws.
    public func delete(id: String) async throws(APIError) -> Int {
        try await send(method: "DELETE", path: ["items", id]).status
    }

    /// `POST /items/{id}/known`. Returns the status code, whatever it is, except a throttling answer with
    /// `Retry-After`, which throws.
    public func markKnown(id: String) async throws(APIError) -> Int {
        try await send(method: "POST", path: ["items", id, "known"]).status
    }

    // MARK: - Account

    /// `POST /account/register`: links this Mac to the account of `request.email`, creating it when the
    /// email is new. Needs no token, so it takes the Worker URL itself.
    public func register(workerURL: URL, request: RegisterRequest) async throws(RegisterError) -> RegisterResponse {
        let body: Data
        do {
            body = try JSONEncoder().encode(request)
        } catch {
            throw .api(.decoding)
        }
        let response: HTTPResponse
        do {
            response = try await perform(base: workerURL, token: nil, method: "POST", path: ["account", "register"], body: body)
        } catch {
            throw .api(error)
        }
        switch (response.status, Self.errorCode(in: response.body)) {
        case (201, _):
            do {
                return try JSONDecoder().decode(RegisterResponse.self, from: response.body)
            } catch {
                throw .api(.decoding)
            }
        case (409, "email_taken"): throw .emailTaken
        case (400, "invalid_email"): throw .invalidEmail
        case (400, "invalid_code"): throw .invalidCode
        default: throw .api(.status(response.status))
        }
    }

    /// `GET /me`: the account of this Mac and where its Realtime signal comes from.
    public func getMe() async throws(APIError) -> MeResponse {
        let response = try await send(method: "GET", path: ["me"])
        guard response.status == 200 else { throw .status(response.status) }
        do {
            return try JSONDecoder().decode(MeResponse.self, from: response.body)
        } catch {
            throw .decoding
        }
    }

    /// `PATCH /me` with `{"timezone": identifier}`: sets the account's timezone. Returns the status code,
    /// whatever it is, except a throttling answer with `Retry-After`, which throws.
    public func updateTimezone(_ identifier: String) async throws(APIError) -> Int {
        let body: Data
        do {
            body = try JSONEncoder().encode(["timezone": identifier])
        } catch {
            throw .decoding
        }
        return try await send(method: "PATCH", path: ["me"], body: body).status
    }

    /// `POST /me/login-code`: a new sign-in code, replacing the account's previous one.
    public func loginCode() async throws(APIError) -> LoginCode {
        let response = try await send(method: "POST", path: ["me", "login-code"])
        guard response.status == 200 else { throw .status(response.status) }
        do {
            return try ServerJSON.makeDecoder().decode(LoginCode.self, from: response.body)
        } catch {
            throw .decoding
        }
    }

    /// `DELETE /me/device`: unlinks this Mac; its token stops working.
    public func unlinkDevice() async throws(APIError) {
        let response = try await send(method: "DELETE", path: ["me", "device"])
        guard response.status == 204 else { throw .status(response.status) }
    }

    // MARK: - Sending

    /// Sends one request with the stored credentials. A 429 or 503 with a `Retry-After` in seconds throws
    /// `.throttled`, whatever the call; any other response is returned.
    private func send(method: String, path: [String], query: [URLQueryItem] = [], body: Data? = nil) async throws(APIError) -> HTTPResponse {
        guard let credentials = credentials() else { throw .notConfigured }
        return try await perform(base: credentials.workerURL, token: credentials.clientToken, method: method, path: path, query: query, body: body)
    }

    /// Sends one request to `base`, with `token` as the bearer when there is one.
    private func perform(
        base: URL, token: String?, method: String, path: [String], query: [URLQueryItem] = [], body: Data? = nil
    ) async throws(APIError) -> HTTPResponse {
        var url = base
        for component in path {
            // The id goes into the path exactly as the server returned it; only percent-encoded.
            url.append(path: component, directoryHint: .notDirectory)
        }
        if !query.isEmpty {
            url.append(queryItems: query)
        }
        var request = URLRequest(url: url, timeoutInterval: Self.timeout)
        request.httpMethod = method
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let response: HTTPResponse
        do {
            response = try await transport.send(request)
        } catch {
            throw .network
        }
        if response.status == 429 || response.status == 503, let retryAfter = response.retryAfter {
            throw .throttled(status: response.status, retryAfter: retryAfter)
        }
        return response
    }

    /// The `error` of a `{"error": "…"}` body, if it is one.
    private static func errorCode(in body: Data) -> String? {
        struct ErrorBody: Decodable { let error: String }
        return try? JSONDecoder().decode(ErrorBody.self, from: body).error
    }
}
