import Foundation
import Testing
@testable import OSWidgetKit

@Suite("Circuit breaker")
struct CircuitBreakerTests {
    static let start = TestData.now

    private static func at(_ seconds: TimeInterval) -> Date {
        start.addingTimeInterval(seconds)
    }

    /// A breaker after `count` failed rounds at `start`, each a 503 with the network up.
    private static func failed(_ count: Int, jitter: Double = 1, retryAfter: TimeInterval? = nil) -> CircuitBreaker {
        var breaker = CircuitBreaker()
        for _ in 0..<count {
            _ = breaker.permission(now: start)
            breaker.recordFailure(.status(503), retryAfter: retryAfter, networkUp: true, now: start, jitter: jitter)
        }
        return breaker
    }

    // MARK: Opening

    @Test func fourFailedRoundsStayClosedAndTheFifthOpensForThirtySeconds() {
        let four = Self.failed(4)
        #expect(four.state == .closed)
        #expect(four.failures == 4)
        var copy = four
        #expect(copy.permission(now: Self.start) == .run)

        var five = Self.failed(5)
        #expect(five.state == .open(until: Self.at(30)))
        #expect(five.permission(now: Self.at(29)) == .wait(until: Self.at(30)))
        #expect(five.retryAt == Self.at(30))
    }

    @Test(arguments: [(0.8, 24.0), (1.2, 36.0)])
    func jitterScalesThePause(jitter: Double, pause: TimeInterval) {
        #expect(Self.failed(5, jitter: jitter).state == .open(until: Self.at(pause)))
    }

    @Test func eachFailedTrialDoublesThePauseUpToFifteenMinutesAndSuccessStartsOver() {
        var breaker = Self.failed(5)
        var now = Self.start
        var pauses: [TimeInterval] = []
        for _ in 0..<7 {
            guard case .open(let until) = breaker.state else {
                Issue.record("not open: \(breaker.state)")
                return
            }
            pauses.append(until.timeIntervalSince(now))
            now = until
            #expect(breaker.permission(now: now) == .trial)
            #expect(breaker.state == .halfOpen)
            breaker.recordFailure(.network, networkUp: true, now: now, jitter: 1)
        }
        #expect(pauses == [30, 60, 120, 240, 480, 900, 900])

        now = breaker.retryAt!
        #expect(breaker.permission(now: now) == .trial)
        breaker.recordSuccess()
        #expect(breaker.state == .closed)
        #expect(breaker.openings == 0)
        for _ in 0..<5 {
            breaker.recordFailure(.status(502), networkUp: true, now: now, jitter: 1)
        }
        #expect(breaker.state == .open(until: now.addingTimeInterval(30)))
    }

    @Test func aTrialThatFailsWithoutCountingClosesTheCircuit() {
        var breaker = Self.failed(5)
        #expect(breaker.permission(now: Self.at(30)) == .trial)
        breaker.recordFailure(.network, networkUp: false, now: Self.at(30), jitter: 1)
        #expect(breaker.state == .closed)
        #expect(breaker.failures == 0)
    }

    // MARK: Retry-After

    @Test(arguments: [(120.0, 120.0), (3600.0, 900.0), (10.0, 30.0)])
    func retryAfterOnTheFifthFailureSetsThePause(retryAfter: TimeInterval, pause: TimeInterval) {
        var breaker = Self.failed(4)
        breaker.recordFailure(.throttled(status: 429, retryAfter: retryAfter), retryAfter: retryAfter, networkUp: true, now: Self.start, jitter: 1)
        #expect(breaker.state == .open(until: Self.at(pause)))
    }

    @Test func retryAfterBelowTheThresholdHoldsRoundsBackWithoutOpening() {
        var breaker = CircuitBreaker()
        breaker.recordFailure(.throttled(status: 503, retryAfter: 120), retryAfter: 120, networkUp: true, now: Self.start, jitter: 1)
        #expect(breaker.state == .closed)
        #expect(breaker.permission(now: Self.at(119)) == .wait(until: Self.at(120)))
        #expect(breaker.permission(now: Self.at(120)) == .run)
    }

    // MARK: What counts

    @Test func failuresWithoutANetworkPathAreNotCounted() {
        var breaker = CircuitBreaker()
        for _ in 0..<10 {
            breaker.recordFailure(.network, networkUp: false, now: Self.start, jitter: 1)
        }
        #expect(breaker.state == .closed)
        #expect(breaker.failures == 0)
    }

    @Test(arguments: [APIError.status(404), .status(400), .decoding])
    func answersThatAreNotTemporaryAreNotCounted(error: APIError) {
        var breaker = CircuitBreaker()
        for _ in 0..<10 {
            breaker.recordFailure(error, networkUp: true, now: Self.start, jitter: 1)
        }
        #expect(breaker.state == .closed)
    }

    @Test(arguments: [APIError.network, .status(408), .status(429), .status(500), .status(503), .throttled(status: 429, retryAfter: 1)])
    func temporaryErrorsWithANetworkPathAreCounted(error: APIError) {
        #expect(CircuitBreaker.counts(error, networkUp: true))
        #expect(!CircuitBreaker.counts(error, networkUp: false))
    }

    // MARK: Refused token

    @Test func aRefusedTokenBlocksForThirtyMinutesThenAllowsOneTrial() {
        var breaker = CircuitBreaker()
        breaker.recordFailure(.status(401), networkUp: true, now: Self.start, jitter: 1)
        #expect(breaker.state == .authBlocked(until: Self.at(1800)))
        #expect(breaker.permission(now: Self.at(1799)) == .wait(until: Self.at(1800)))
        #expect(breaker.permission(now: Self.at(1800)) == .trial)
        breaker.recordFailure(.status(403), networkUp: true, now: Self.at(1800), jitter: 1)
        #expect(breaker.state == .authBlocked(until: Self.at(3600)))
    }

    @Test func resetClosesAnOpenOrBlockedCircuit() {
        var open = Self.failed(5)
        open.reset()
        #expect(open == CircuitBreaker())

        var blocked = CircuitBreaker()
        blocked.recordFailure(.status(401), networkUp: true, now: Self.start, jitter: 1)
        blocked.reset()
        #expect(blocked.permission(now: Self.start) == .run)
    }

    @Test func tryingAgainNowAllowsTheTrialAtOnce() {
        var breaker = Self.failed(5)
        breaker.allowTrialNow(now: Self.at(1))
        #expect(breaker.permission(now: Self.at(1)) == .trial)
    }

    // MARK: Sleep

    @Test func wakingForgetsTheFailuresCountedBeforeTheSleep() {
        var breaker = Self.failed(4)
        breaker.didWake()
        breaker.recordFailure(.network, networkUp: true, now: Self.start, jitter: 1)
        #expect(breaker.state == .closed)
        #expect(breaker.failures == 1)

        var open = Self.failed(5)
        open.didWake()
        #expect(open.state == .open(until: Self.at(30)))
    }

    // MARK: Retry-After header

    @Test(arguments: [("120", 120.0 as TimeInterval?), (" 5 ", 5), ("0", 0), ("-1", nil), ("Wed, 21 Oct 2026 07:28:00 GMT", nil), (nil, nil)])
    func retryAfterIsReadInSeconds(value: String?, expected: TimeInterval?) {
        #expect(HTTPResponse.parseRetryAfter(value) == expected)
    }

    @Test func aThrottlingAnswerWithRetryAfterCarriesItAndOneWithoutDoesNot() async throws {
        let client = { (response: HTTPResponse) in
            APIClient(credentials: { SyncTestData.credentials }, transport: CannedTransport(response))
        }
        await #expect(throws: APIError.throttled(status: 503, retryAfter: 30)) {
            _ = try await client(HTTPResponse(status: 503, retryAfter: 30)).getEvents(since: 0)
        }
        await #expect(throws: APIError.throttled(status: 429, retryAfter: 120)) {
            _ = try await client(HTTPResponse(status: 429, retryAfter: 120)).patchRead(id: "a", read: true)
        }
        await #expect(throws: APIError.status(503)) {
            _ = try await client(HTTPResponse(status: 503)).getEvents(since: 0)
        }
        // Retry-After on another status is not a throttling answer.
        #expect(try await client(HTTPResponse(status: 500, retryAfter: 30)).delete(id: "a") == 500)
        #expect(APIError.throttled(status: 429, retryAfter: 120).retryAfter == 120)
        #expect(APIError.status(429).retryAfter == nil)
    }
}
