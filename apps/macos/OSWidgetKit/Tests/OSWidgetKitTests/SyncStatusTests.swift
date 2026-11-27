import Foundation
import Testing
@testable import OSWidgetKit

@Suite("Sync status")
struct SyncStatusTests {
    static let start = Date(timeIntervalSince1970: 1_800_000_000)

    /// Runs one round per entry, `(seconds after start, outcome, network up)`, and returns the status
    /// after each round.
    private static func run(
        _ rounds: [(TimeInterval, SyncStatus.Outcome, Bool)],
        from tracking: SyncStatus.Tracking = SyncStatus.Tracking()
    ) -> [SyncStatus?] {
        var tracking = tracking
        return rounds.map { seconds, outcome, networkUp in
            tracking = SyncStatus.next(current: tracking, outcome: outcome, networkUp: networkUp, now: start + seconds)
            return tracking.status
        }
    }

    private static let synced = SyncStatus.Tracking(status: .ok(lastSuccess: start), lastSuccess: start)

    @Test func networkErrorsForAMinuteThenSuccessNeverReportTheServer() {
        let failing = stride(from: 10.0, through: 70, by: 10).map { ($0, SyncStatus.Outcome.failure(.network), true) }

        let statuses = Self.run(failing + [(80, .success, true)], from: Self.synced)

        #expect(statuses.dropLast().allSatisfy { $0 == .ok(lastSuccess: Self.start) })
        #expect(statuses.last == .ok(lastSuccess: Self.start + 80))
    }

    @Test func serverErrorsForMoreThanTwoMinutesWithNetworkReportTheServer() {
        let statuses = Self.run(
            [(10, .failure(.status(503)), true), (70, .failure(.status(500)), true),
             (129, .failure(.status(502)), true), (140, .failure(.status(503)), true)],
            from: Self.synced
        )

        #expect(statuses[0] == .ok(lastSuccess: Self.start))
        #expect(statuses[2] == .ok(lastSuccess: Self.start))
        #expect(statuses[3] == .serverUnreachable(since: Self.start + 10, lastSuccess: Self.start))
    }

    @Test func aServerDownSinceLaunchIsReportedWithoutALastSuccess() {
        let statuses = Self.run([(0, .failure(.decoding), true), (130, .failure(.status(404)), true)])

        #expect(statuses == [nil, .serverUnreachable(since: Self.start, lastSuccess: nil)])
    }

    @Test func noNetworkIsOfflineAtOnceAndRestartsTheFailingStretch() {
        let statuses = Self.run(
            [(10, .failure(.status(500)), true), (100, .failure(.network), false),
             (150, .failure(.network), true), (200, .failure(.network), true)],
            from: Self.synced
        )

        #expect(statuses[1] == .offline(lastSuccess: Self.start))
        // The stretch restarted at 150 s, so 50 s later it is still under the threshold.
        #expect(statuses[2] == .offline(lastSuccess: Self.start))
        #expect(statuses[3] == .offline(lastSuccess: Self.start))
    }

    @Test(arguments: [401, 403])
    func refusedTokenIsAuthFailedAtOnce(code: Int) {
        let statuses = Self.run([(1, .failure(.status(code)), true)], from: Self.synced)

        #expect(statuses == [.authFailed(code: code)])
    }

    @Test func authFailedThenSuccessIsOk() {
        let statuses = Self.run([(1, .failure(.status(401)), true), (60, .success, true)], from: Self.synced)

        #expect(statuses == [.authFailed(code: 401), .ok(lastSuccess: Self.start + 60)])
    }

    @Test func missingCredentialsAreNotConfigured() {
        let statuses = Self.run([(1, .failure(.notConfigured), true), (2, .failure(.notConfigured), false)])

        #expect(statuses == [.notConfigured, .notConfigured])
    }

    @Test func onlyServerAndTokenProblemsWarnAndOnlyTheTokenAsksForSettings() {
        let all: [SyncStatus] = [
            .ok(lastSuccess: Self.start), .offline(lastSuccess: nil),
            .serverUnreachable(since: Self.start, lastSuccess: nil), .authFailed(code: 401), .notConfigured,
        ]

        #expect(all.map(\.isWarning) == [false, false, true, true, false])
        #expect(all.map(\.needsSettings) == [false, false, false, true, false])
        #expect(all.map(\.logName) == ["ok", "offline", "server_unreachable", "auth_failed", "not_configured"])
    }

    @Test func messagesNameTheStateAndTheLastSuccess() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Ho_Chi_Minh"))
        let lastSuccess = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 27, hour: 9, minute: 5)))
        let sameDay = lastSuccess + 3600
        let nextDay = lastSuccess + 86_400

        #expect(SyncStatus.ok(lastSuccess: lastSuccess).message(now: sameDay, calendar: calendar) == nil)
        #expect(SyncStatus.offline(lastSuccess: lastSuccess).message(now: sameDay, calendar: calendar)
            == "Ngoại tuyến · đồng bộ lần cuối 09:05")
        #expect(SyncStatus.serverUnreachable(since: sameDay, lastSuccess: lastSuccess).message(now: nextDay, calendar: calendar)
            == "Máy chủ không phản hồi · đồng bộ lần cuối 09:05 ngày 27/11")
        #expect(SyncStatus.offline(lastSuccess: nil).message(now: sameDay, calendar: calendar)
            == "Ngoại tuyến · chưa đồng bộ lần nào")
        #expect(SyncStatus.authFailed(code: 403).message(now: sameDay, calendar: calendar) == "Token sai (lỗi 403)")
        #expect(SyncStatus.notConfigured.message(now: sameDay, calendar: calendar) == "Chưa cấu hình máy chủ")
    }
}
