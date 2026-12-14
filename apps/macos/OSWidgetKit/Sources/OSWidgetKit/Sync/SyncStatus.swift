import Foundation

/// How the app's connection to the server stands, as the user should see it. The sync engine works it
/// out after every round from the round's outcome and whether the Mac has a network path.
///
/// A server that keeps failing is only reported once the failures have lasted `unreachableThreshold`,
/// so a round that fails right after waking, before the network is fully up, does not raise a warning.
/// Any other cause that keeps the client from reaching the server (for example a pause between
/// attempts) can be shown as `serverUnreachable` too.
public enum SyncStatus: Sendable, Equatable {
    /// The last round succeeded.
    case ok(lastSuccess: Date)
    /// The Mac has no network path, so the server was not reachable.
    case offline(lastSuccess: Date?)
    /// The Mac has a network path but rounds have kept failing since `since`. `retryAt` is when the
    /// client calls the server again, while it is holding back.
    case serverUnreachable(since: Date, lastSuccess: Date?, retryAt: Date? = nil)
    /// The server refused the token (401 or 403).
    case authFailed(code: Int)
    /// The Worker URL or the token is missing.
    case notConfigured

    /// How long rounds must keep failing, with the network up, before the server counts as unreachable.
    public static let unreachableThreshold: TimeInterval = 120

    /// What a round ended with.
    public enum Outcome: Sendable, Equatable {
        case success
        case failure(APIError)
    }

    /// The status plus what deciding the next one needs to remember: when the last round succeeded and
    /// since when rounds have been failing while the network was up.
    public struct Tracking: Sendable, Equatable {
        /// `nil` until a round has given something to report.
        public var status: SyncStatus?
        public var lastSuccess: Date?
        public var failingSince: Date?

        public init(status: SyncStatus? = nil, lastSuccess: Date? = nil, failingSince: Date? = nil) {
            self.status = status
            self.lastSuccess = lastSuccess
            self.failingSince = failingSince
        }
    }

    /// The tracking after a round that ended with `outcome` at `now`.
    ///
    /// A success is `ok` at once. A refused token (401, 403) is `authFailed` at once, and a missing URL or
    /// token is `notConfigured`. Any other failure without a network path is `offline`. Any other failure
    /// with a network path starts or continues a failing stretch: once it has lasted the threshold it is
    /// `serverUnreachable`, before that the previous status stays.
    public static func next(current: Tracking, outcome: Outcome, networkUp: Bool, now: Date) -> Tracking {
        var next = current
        switch outcome {
        case .success:
            next.lastSuccess = now
            next.failingSince = nil
            next.status = .ok(lastSuccess: now)
        case .failure(let error) where error.isAuthFailure:
            next.failingSince = nil
            if case .status(let code) = error {
                next.status = .authFailed(code: code)
            }
        case .failure(.notConfigured):
            next.failingSince = nil
            next.status = .notConfigured
        case .failure where !networkUp:
            next.failingSince = nil
            next.status = .offline(lastSuccess: current.lastSuccess)
        case .failure:
            let since = current.failingSince ?? now
            next.failingSince = since
            if now.timeIntervalSince(since) >= unreachableThreshold {
                next.status = .serverUnreachable(since: since, lastSuccess: current.lastSuccess)
            }
        }
        return next
    }

    // MARK: - Presentation

    /// The state's name in the `sync.status` log line.
    public var logName: String {
        switch self {
        case .ok: "ok"
        case .offline: "offline"
        case .serverUnreachable: "server_unreachable"
        case .authFailed: "auth_failed"
        case .notConfigured: "not_configured"
        }
    }

    /// True when the menu bar icon should switch to the warning symbol. Being offline does not, so a
    /// flaky Wi-Fi never makes the icon flicker.
    public var isWarning: Bool {
        switch self {
        case .serverUnreachable, .authFailed: true
        case .ok, .offline, .notConfigured: false
        }
    }

    /// True when the status line should offer to try again now: the server is unreachable or refused the
    /// token, and the client is holding back.
    public var offersRetry: Bool {
        switch self {
        case .serverUnreachable, .authFailed: true
        case .ok, .offline, .notConfigured: false
        }
    }

    /// True when the status line should offer to open the settings.
    public var needsSettings: Bool {
        if case .authFailed = self { true } else { false }
    }

    /// The line shown at the top of the menu and the item list, or `nil` when there is nothing to say.
    public func message(now: Date, calendar: Calendar = .current) -> String? {
        switch self {
        case .ok:
            nil
        case .offline(let lastSuccess):
            "Ngoại tuyến · \(Self.lastSuccessText(lastSuccess, now: now, calendar: calendar))"
        case .serverUnreachable(_, let lastSuccess, let retryAt):
            "Máy chủ không phản hồi · \(Self.lastSuccessText(lastSuccess, now: now, calendar: calendar))"
                + (retryAt.map { " · thử lại lúc \(Self.timeText($0, calendar: calendar))" } ?? "")
        case .authFailed(401):
            "Máy này chưa liên kết hoặc đã bị huỷ liên kết"
        case .authFailed(let code):
            "Token sai (lỗi \(code))"
        case .notConfigured:
            "Chưa cấu hình máy chủ"
        }
    }

    /// "đồng bộ lần cuối 14:05", with the day when it was not today, or "chưa đồng bộ lần nào".
    static func lastSuccessText(_ date: Date?, now: Date, calendar: Calendar) -> String {
        guard let date else { return "chưa đồng bộ lần nào" }
        let parts = calendar.dateComponents([.day, .month], from: date)
        let time = timeText(date, calendar: calendar)
        if calendar.isDate(date, inSameDayAs: now) {
            return "đồng bộ lần cuối \(time)"
        }
        return "đồng bộ lần cuối \(time) ngày \(String(format: "%02d/%02d", parts.day ?? 0, parts.month ?? 0))"
    }

    /// "14:05".
    static func timeText(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }
}
