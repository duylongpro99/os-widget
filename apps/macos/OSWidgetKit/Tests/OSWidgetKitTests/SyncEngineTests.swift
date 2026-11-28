import Foundation
import Synchronization
import Testing
@testable import OSWidgetKit

@MainActor
@Suite("Sync engine")
struct SyncEngineTests {
    let server = FakeServer()
    let logs = LogRecorder()
    let clock = TestClock()

    private func makeStore() -> ItemStore {
        ItemStore(location: nil, now: clock.function)
    }

    private func makeEngine(
        _ store: ItemStore,
        credentials: ServerCredentials? = SyncTestData.credentials,
        transport: (any HTTPTransport)? = nil,
        sleep: @escaping @Sendable (Duration) async throws -> Void = SyncTestData.neverSleep,
        networkUp: @escaping @Sendable () -> Bool = { true }
    ) -> SyncEngine {
        SyncEngine(
            api: APIClient(credentials: { credentials }, transport: transport ?? server),
            store: store,
            now: clock.function,
            sleep: sleep,
            log: logs.log,
            networkUp: networkUp,
            jitter: { 1 }
        )
    }

    /// A store already synced with the server at its current `seq`, without recording requests.
    private func syncedStore(items: [Item] = []) -> ItemStore {
        let store = makeStore()
        store.replaceAll(items: items, seq: server.seq)
        return store
    }

    private static func item(_ id: String, createdSecondsAgo: TimeInterval = 60) -> Item {
        TestData.item(id, createdSecondsAgo: createdSecondsAgo, expiresIn: nil)
    }

    // MARK: First sync

    @Test func firstSyncFetchesItemsOnlyAndAnnouncesNothing() async {
        server.publish(Self.item("a"))
        server.publish(Self.item("b"))
        let store = makeStore()

        await makeEngine(store).sync()

        #expect(server.requestLines == ["GET /items"])
        #expect(Set(store.visibleItems.map(\.id)) == ["a", "b"])
        #expect(store.cursor == 2)
        #expect(store.announcement == nil)
        #expect(logs.all.contains("sync.reconcile items=2"))
    }

    // MARK: Events

    @Test func fullPagesAreFollowedWithTheLastSeq() async {
        let store = makeStore()
        store.replaceAll(items: [], seq: 0)
        for index in 1...150 {
            server.logEvent(.read, id: "missing-\(index)")
        }

        await makeEngine(store).sync()

        #expect(server.requestLines == ["GET /events?limit=100&since=0", "GET /events?limit=100&since=100"])
        #expect(store.cursor == 150)
        #expect(logs.all.contains("sync.applied seq=1..150 new=0"))
    }

    @Test func newItemsOfEveryPageAreAnnouncedOnceAtTheEndOfTheRound() async {
        let store = syncedStore()
        let ids = (1...120).map { String(format: "n%03d", $0) }
        for (index, id) in ids.enumerated() {
            server.publish(Self.item(id, createdSecondsAgo: Double(1000 - index)))
        }

        await makeEngine(store).sync()

        #expect(server.requests.count == 2)
        #expect(store.announcement?.serial == 1)
        #expect(store.announcement?.items.map(\.id) == ids.reversed())
    }

    @Test func aShortPageEndsTheFetch() async {
        let store = makeStore()
        store.replaceAll(items: [], seq: 0)
        for index in 1...99 {
            server.logEvent(.read, id: "missing-\(index)")
        }

        await makeEngine(store).sync()

        #expect(server.requestLines == ["GET /events?limit=100&since=0"])
    }

    @Test(arguments: [(Int64(50), "30"), (Int64(20), "0"), (Int64(5), "0")])
    func fetchStartsTwentyBeforeTheCursorButNotBelowZero(cursor: Int64, since: String) async {
        let store = makeStore()
        store.replaceAll(items: [], seq: cursor)

        await makeEngine(store).sync()

        #expect(server.requests.first?.query["since"] == since)
    }

    @Test func roundsNeverOverlap() async {
        let store = makeStore()
        let engine = makeEngine(store)
        server.hold()

        let first = Task { await engine.sync() }
        let reached1 = await eventually { [logs] in logs.count("sync.start") == 1 }
        #expect(reached1)
        await engine.sync()
        await engine.sync()
        await engine.sync()
        server.release()
        await first.value

        #expect(logs.count("sync.start") == 2)
        #expect(server.requestLines == ["GET /items", "GET /events?limit=100&since=0"])
    }

    @Test func offlineThenOnlineBringsEveryMissedItemOnce() async {
        server.publish(Self.item("old"))
        let store = syncedStore(items: [Self.item("old")])
        let engine = makeEngine(store)

        server.setOffline(true)
        for (index, id) in ["x", "y", "z"].enumerated() {
            server.publish(Self.item(id, createdSecondsAgo: Double(30 - index)))
        }
        await engine.sync()
        #expect(store.visibleItems.map(\.id) == ["old"])
        #expect(logs.all.contains("sync.retry in=2s reason=network"))

        server.setOffline(false)
        await engine.sync()

        #expect(store.visibleItems.map(\.id) == ["z", "y", "x", "old"])
        #expect(store.items.count == 4)
        #expect(store.announcement?.serial == 1)
        #expect(store.announcement?.items.map(\.id) == ["z", "y", "x"])

        await engine.sync()
        #expect(store.items.count == 4)
        #expect(store.announcement?.serial == 1)
    }

    /// Without a network path the failures say nothing about the server, so the circuit stays closed and
    /// the round backoff alone spaces the tries.
    @Test func retriesBackOffAndResetAfterSuccess() async {
        let delays = Mutex<[Duration]>([])
        let store = syncedStore()
        let engine = makeEngine(store, sleep: { delay in
            delays.withLock { $0.append(delay) }
            throw CancellationError()
        }, networkUp: { false })

        server.setOffline(true)
        for _ in 0..<7 {
            await engine.sync()
        }
        server.setOffline(false)
        await engine.sync()
        server.setOffline(true)
        await engine.sync()

        let reached2 = await eventually { delays.withLock { $0.count } == 8 }
        #expect(reached2)
        #expect(delays.withLock { $0 } == [2, 4, 8, 16, 32, 60, 60, 2].map { Duration.seconds($0) })
    }

    @Test func aScheduledRetryRunsARound() async {
        let store = syncedStore()
        let engine = makeEngine(store, sleep: { _ in })
        server.setOffline(true)
        await engine.sync()
        server.setOffline(false)

        let reached3 = await eventually { [server] in server.requests.count == 1 }
        #expect(reached3)
        #expect(server.requestLines == ["GET /events?limit=100&since=0"])
    }

    // MARK: Circuit breaker

    @Test func fourFailedRoundsKeepCallingAndTheFifthOpensTheCircuitForThirtySeconds() async {
        let transport = ScriptedTransport(HTTPResponse(status: 503))
        let delays = Mutex<[Duration]>([])
        let engine = makeEngine(syncedStore(), transport: transport, sleep: { delay in
            delays.withLock { $0.append(delay) }
            throw CancellationError()
        })

        for _ in 0..<4 {
            await engine.sync()
        }
        #expect(transport.count == 4)
        #expect(logs.count("sync.circuit") == 0)

        await engine.sync()
        #expect(transport.count == 5)
        #expect(logs.all.contains("sync.circuit state=open failures=5 cooldown_s=30"))
        #expect(await engine.status == .serverUnreachable(since: clock.now, lastSuccess: nil, retryAt: clock.now + 30))

        clock.advance(by: 29)
        for _ in 0..<3 {
            await engine.sync()
        }
        #expect(transport.count == 5)
        let scheduled = await eventually { delays.withLock { $0.count } == 5 }
        #expect(scheduled)
        #expect(delays.withLock { $0 } == [2, 4, 8, 16, 30].map { Duration.seconds($0) })
    }

    @Test func eachFailedTrialDoublesThePauseUpToFifteenMinutesAndSuccessStartsOver() async {
        let transport = ScriptedTransport(HTTPResponse(status: 502))
        let store = syncedStore()
        let engine = makeEngine(store, transport: transport)
        for _ in 0..<5 {
            await engine.sync()
        }

        var pauses: [Int] = []
        for _ in 0..<7 {
            guard case .serverUnreachable(_, _, let retryAt?) = await engine.status else {
                Issue.record("no retry time")
                return
            }
            pauses.append(Int(retryAt.timeIntervalSince(clock.now).rounded()))
            clock.advance(by: retryAt.timeIntervalSince(clock.now))
            let before = transport.count
            await engine.sync()
            await engine.sync()
            #expect(transport.count == before + 1)
        }
        #expect(pauses == [30, 60, 120, 240, 480, 900, 900])
        #expect(logs.all.contains("sync.circuit state=half_open failures=5 cooldown_s=0"))
        #expect(logs.all.contains("sync.circuit state=open failures=6 cooldown_s=60"))

        clock.advance(by: 900)
        transport.respond(with: try! eventsBody())
        await engine.sync()
        #expect(await engine.status == .ok(lastSuccess: clock.now))
        #expect(logs.all.last { $0.hasPrefix("sync.circuit") } == "sync.circuit state=closed failures=0 cooldown_s=0")

        transport.respond(with: HTTPResponse(status: 500))
        for _ in 0..<5 {
            await engine.sync()
        }
        #expect(await engine.status == .serverUnreachable(since: clock.now, lastSuccess: clock.now, retryAt: clock.now + 30))
    }

    @Test(arguments: [(120.0, 120.0), (3600.0, 900.0)])
    func retryAfterOnTheFifthFailureSetsThePause(retryAfter: TimeInterval, pause: TimeInterval) async {
        let transport = ScriptedTransport(HTTPResponse(status: 503))
        let engine = makeEngine(syncedStore(), transport: transport)
        for _ in 0..<4 {
            await engine.sync()
        }
        transport.respond(with: HTTPResponse(status: 429, retryAfter: retryAfter))
        await engine.sync()

        #expect(await engine.status == .serverUnreachable(since: clock.now, lastSuccess: nil, retryAt: clock.now + pause))
        clock.advance(by: pause - 1)
        await engine.sync()
        #expect(transport.count == 5)
    }

    @Test func aRetryAfterBelowTheThresholdDelaysTheRetryAndHoldsTriggersBack() async {
        let transport = ScriptedTransport(HTTPResponse(status: 503, retryAfter: 120))
        let delays = Mutex<[Duration]>([])
        let engine = makeEngine(syncedStore(), transport: transport, sleep: { delay in
            delays.withLock { $0.append(delay) }
            throw CancellationError()
        })

        await engine.sync()
        clock.advance(by: 60)
        await engine.sync()

        #expect(transport.count == 1)
        #expect(logs.all.contains("sync.retry in=120s reason=status_503"))
        clock.advance(by: 60)
        await engine.sync()
        #expect(transport.count == 2)
    }

    @Test func aRefusedTokenBlocksTriggersUntilAThirtyMinuteTrialOrASettingsChange() async {
        let transport = ScriptedTransport(HTTPResponse(status: 401))
        let delays = Mutex<[Duration]>([])
        let engine = makeEngine(syncedStore(), transport: transport, sleep: { delay in
            delays.withLock { $0.append(delay) }
            throw CancellationError()
        })

        await engine.sync()
        #expect(await engine.status == .authFailed(code: 401))
        #expect(logs.all.contains("sync.circuit state=auth_blocked failures=0 cooldown_s=1800"))
        clock.advance(by: 29 * 60)
        await engine.sync()
        await engine.sync()
        #expect(transport.count == 1)

        clock.advance(by: 60)
        await engine.sync()
        await engine.sync()
        #expect(transport.count == 2)
        let scheduled = await eventually { delays.withLock { $0.count } == 2 }
        #expect(scheduled)
        #expect(delays.withLock { $0 } == [.seconds(1800), .seconds(1800)])

        transport.respond(with: try! eventsBody())
        await engine.settingsChanged()
        await engine.sync()
        #expect(transport.count == 3)
        #expect(await engine.status == .ok(lastSuccess: clock.now))
    }

    @Test func tryingAgainNowRunsTheTrialAtOnce() async {
        let transport = ScriptedTransport(HTTPResponse(status: 503))
        let engine = makeEngine(syncedStore(), transport: transport)
        for _ in 0..<5 {
            await engine.sync()
        }
        transport.respond(with: try! eventsBody())

        await engine.retryNow()

        #expect(transport.count == 6)
        #expect(await engine.status == .ok(lastSuccess: clock.now))
    }

    @Test func tryingAgainNowSeveralTimesWhileTheServerFailsRunsOneTrial() async {
        let transport = ScriptedTransport(HTTPResponse(status: 503))
        let engine = makeEngine(syncedStore(), transport: transport)
        for _ in 0..<5 {
            await engine.sync()
        }

        async let first: Void = engine.retryNow()
        async let second: Void = engine.retryNow()
        async let third: Void = engine.retryNow()
        _ = await (first, second, third)

        #expect(transport.count == 6)
        #expect(await engine.status == .serverUnreachable(since: clock.now, lastSuccess: nil, retryAt: clock.now + 60))
    }

    /// The retry waits up to the end of a pause, which can be half an hour; an engine let go meanwhile
    /// must not wake up to call the server.
    @Test func aRetryScheduledBeforeTheEngineIsReleasedNeverCallsTheServer() async {
        let transport = ScriptedTransport(HTTPResponse(status: 503))
        let (gate, open) = AsyncStream.makeStream(of: Void.self)
        let sleeping = Counter()
        var engine: SyncEngine? = makeEngine(syncedStore(), transport: transport, sleep: { _ in
            sleeping.increment()
            for await _ in gate {}
        })
        await engine?.sync()
        let scheduled = await eventually { sleeping.count == 1 }
        #expect(scheduled)

        weak let released = engine
        engine = nil
        #expect(released == nil)
        open.finish()
        try? await Task.sleep(for: .milliseconds(200))

        #expect(transport.count == 1)
    }

    @Test func failuresWithoutANetworkPathNeverOpenTheCircuit() async {
        let transport = ScriptedTransport(failing: URLError(.notConnectedToInternet))
        let engine = makeEngine(syncedStore(), transport: transport, networkUp: { false })

        for _ in 0..<10 {
            await engine.sync()
        }

        #expect(transport.count == 10)
        #expect(logs.count("sync.circuit") == 0)
    }

    /// A 404 or an unreadable body is an answer from the server, not a server that is down.
    @Test(arguments: [HTTPResponse(status: 404), HTTPResponse(status: 200, body: Data("nope".utf8))])
    func answersThatAreNotTemporaryNeverOpenTheCircuit(response: HTTPResponse) async {
        let transport = ScriptedTransport(response)
        let engine = makeEngine(syncedStore(), transport: transport)

        for _ in 0..<10 {
            await engine.sync()
        }

        #expect(transport.count == 10)
        #expect(logs.count("sync.circuit") == 0)
    }

    @Test func wakingStartsTheFailingStretchAndTheFailureCountOver() async {
        let transport = ScriptedTransport(failing: URLError(.cannotFindHost))
        let engine = makeEngine(syncedStore(), transport: transport)
        for _ in 0..<4 {
            await engine.sync()
        }
        clock.advance(by: 8 * 60 * 60)
        await engine.didWake()

        await engine.sync()

        #expect(await engine.status == nil)
        #expect(logs.count("sync.circuit") == 0)
    }

    // MARK: Request budget

    @Test func aRoundOutOfBudgetStopsAndTheRestIsSentLaterWithoutLosingAnAction() async {
        let ids = (1...25).map { String(format: "q%02d", $0) }
        let items = ids.map { Self.item($0) }
        items.forEach(server.publish)
        let store = syncedStore(items: items)
        ids.forEach(store.markRead)
        let delays = Mutex<[Duration]>([])
        let engine = makeEngine(store, sleep: { delay in
            delays.withLock { $0.append(delay) }
            throw CancellationError()
        })

        await engine.sync()
        #expect(server.requests.count == 20)
        #expect(store.queue.count == 5)
        #expect(logs.all.contains("sync.rate_limited wait_ms=6000"))
        let scheduled = await eventually { delays.withLock { $0 } == [.seconds(6)] }
        #expect(scheduled)

        await engine.sync()
        #expect(server.requests.count == 20)
        clock.advance(by: 6)
        await engine.sync()
        #expect(server.requestLines.last == "PATCH /items/q21")
        #expect(server.requests.count == 21)

        clock.advance(by: 30)
        await engine.sync()
        #expect(server.requests.count == 26)
        #expect(server.requestLines.last?.hasPrefix("GET /events") == true)
        #expect(store.queue.isEmpty)
        #expect(ids.allSatisfy { store.item(id: $0)?.isRead == true })
        #expect(server.requests.filter { $0.method == "PATCH" }.map { $0.path } == ids.map { "/items/\($0)" })
        #expect(logs.count("sync.circuit") == 0)
    }

    private func eventsBody() throws -> HTTPResponse {
        HTTPResponse(status: 200, body: Data("[]".utf8))
    }

    // MARK: Queue

    @Test func queueIsSentBeforeTheFetch() async {
        let items = ["a", "b"].map { Self.item($0) }
        items.forEach(server.publish)
        let store = syncedStore(items: items)
        store.markRead("a")
        store.delete("b")

        await makeEngine(store).sync()

        #expect(server.requestLines == ["PATCH /items/a", "DELETE /items/b", "GET /events?limit=100&since=0"])
        #expect(store.queue.isEmpty)
        #expect(store.item(id: "a")?.isRead == true)
        #expect(store.visibleItems.map(\.id) == ["a"])
        #expect(logs.all.contains("sync.queue_sent id=a status=204"))
    }

    @Test func notFoundIsDroppedAndServerErrorIsKeptForTheNextRound() async {
        let items = ["a", "b"].map { Self.item($0) }
        items.forEach(server.publish)
        let store = syncedStore(items: items)
        server.force([404], for: "a")
        server.force([503], for: "b")
        store.markRead("a")
        store.markRead("b")
        let engine = makeEngine(store)

        await engine.sync()

        #expect(server.requestLines == ["PATCH /items/a", "PATCH /items/b"])
        #expect(store.queue.map(\.itemId) == ["b"])
        #expect(store.item(id: "b")?.isRead == true)

        await engine.sync()

        #expect(server.requestLines.suffix(2) == ["PATCH /items/b", "GET /events?limit=100&since=0"])
        #expect(store.queue.isEmpty)
    }

    @Test func unauthorizedStopsSendingAndLogs() async {
        let items = ["a", "b"].map { Self.item($0) }
        items.forEach(server.publish)
        let store = syncedStore(items: items)
        server.force([401], for: "a")
        store.markRead("a")
        store.delete("b")

        await makeEngine(store).sync()

        #expect(server.requestLines == ["PATCH /items/a"])
        #expect(store.queue.map(\.itemId) == ["a", "b"])
        #expect(logs.count("sync.auth_failed") == 1)
        #expect(logs.count("sync.retry") == 0)
    }

    // MARK: Status

    @Test(.timeLimit(.minutes(1)))
    func refusedTokenPublishesAuthFailedAndLogsTheStateOnceOverTwoRounds() async {
        let item = Self.item("a")
        server.publish(item)
        let store = syncedStore(items: [item])
        store.markRead("a")
        server.force([401, 401], for: "a")
        let engine = makeEngine(store)
        var published = engine.statuses.makeAsyncIterator()

        await engine.sync()
        let first = await published.next()
        await engine.sync()
        let second = await published.next()

        #expect(first == .authFailed(code: 401))
        #expect(second == .authFailed(code: 401))
        #expect(logs.count("sync.status") == 1)
        #expect(logs.all.contains("sync.status state=auth_failed"))
    }

    @Test func successAfterAFailureLogsEachStateChange() async {
        let store = syncedStore()
        let networkUp = Mutex(false)
        let engine = makeEngine(store, networkUp: { networkUp.withLock { $0 } })

        await engine.sync()
        server.setOffline(true)
        await engine.sync()
        server.setOffline(false)
        networkUp.withLock { $0 = true }
        await engine.sync()

        #expect(logs.all.filter { $0.hasPrefix("sync.status") }
            == ["sync.status state=ok", "sync.status state=offline", "sync.status state=ok"])
        #expect(await engine.status == .ok(lastSuccess: clock.now))
    }

    @Test(.timeLimit(.minutes(1)))
    func theStatusStreamEndsWhenTheEngineGoesAway() async {
        var engine: SyncEngine? = makeEngine(syncedStore())
        let statuses = engine?.statuses
        engine = nil
        var published = statuses?.makeAsyncIterator()

        #expect(await published?.next() == nil)
    }

    // MARK: Reconciliation

    @Test func reconcileRunsAfterTheEventFetchOnceSixHoursPassed() async {
        let items = ["a", "b"].map { Self.item($0) }
        items.forEach(server.publish)
        let store = syncedStore(items: items)
        let engine = makeEngine(store)

        server.purge("b")
        server.publish(Self.item("c", createdSecondsAgo: 1))
        clock.advance(by: 5 * 60 * 60)
        await engine.sync()
        #expect(!server.requestLines.contains("GET /items"))
        #expect(store.item(id: "b") != nil)

        clock.advance(by: 60 * 60 + 1)
        await engine.sync()

        #expect(server.requestLines.suffix(2) == ["GET /events?limit=100&since=0", "GET /items"])
        #expect(store.item(id: "b") == nil)
        #expect(Set(store.visibleItems.map(\.id)) == ["a", "c"])
        #expect(store.lastFullSyncAt == clock.now)
        #expect(store.announcement?.items.map(\.id) == ["c"])
        #expect(store.announcement?.serial == 1)
    }

    @Test func requestedReconcileRunsOnTheNextRound() async {
        let store = syncedStore()
        let engine = makeEngine(store)

        await engine.requestReconcile()
        await engine.sync()
        await engine.sync()

        #expect(server.requestLines == ["GET /events?limit=100&since=0", "GET /items", "GET /events?limit=100&since=0"])
    }

    // MARK: Other devices

    @Test func readOnAnotherDeviceMarksTheItemRead() async {
        let items = ["a", "b"].map { Self.item($0) }
        items.forEach(server.publish)
        let store = syncedStore(items: items)
        #expect(store.unreadCount == 2)

        server.markRead("a")
        await makeEngine(store).sync()

        #expect(store.item(id: "a")?.isRead == true)
        #expect(store.unreadCount == 1)
        #expect(store.announcement == nil)
    }

    // MARK: Configuration

    @Test func withoutCredentialsNothingIsSentAndTheGapIsLoggedOnce() async {
        let store = makeStore()
        let engine = makeEngine(store, credentials: nil)

        await engine.sync()
        await engine.sync()

        #expect(server.requests.isEmpty)
        #expect(logs.all == ["sync.not_configured", "sync.status state=not_configured"])
        #expect(await engine.status == .notConfigured)
    }

    @Test func signalsTriggerRounds() async {
        let store = syncedStore()
        let engine = makeEngine(store)
        let (stream, continuation) = AsyncStream.makeStream(of: Void.self)
        let listening = Task { await engine.listen(to: SyncTestSignal(signals: stream)) }
        continuation.yield()
        let reached4 = await eventually { [logs] in logs.count("sync.start") >= 1 }
        #expect(reached4)
        continuation.finish()
        await listening.value
    }

    // MARK: Queue watcher

    @Test func aNewActionTriggersOneSyncAndDrainingTriggersNone() async throws {
        let store = syncedStore(items: ["a", "b"].map { Self.item($0) })
        let triggered = Counter()
        let watcher = QueueWatcher(store: store) { triggered.increment() }
        watcher.start()

        store.markRead("a")
        let reached5 = await eventually { triggered.count == 1 }
        #expect(reached5)

        let action = try #require(store.queue.first)
        store.complete(action, outcome: .retry)
        store.complete(action, outcome: .done)
        try await Task.sleep(for: .milliseconds(100))
        #expect(triggered.count == 1)
        #expect(store.queue.isEmpty)

        store.delete("b")
        let reached6 = await eventually { triggered.count == 2 }
        #expect(reached6)
        watcher.stop()
        store.markRead("a")
        try await Task.sleep(for: .milliseconds(100))
        #expect(triggered.count == 2)
    }
}

/// Answers every request with the current response, or fails, and counts the requests.
final class ScriptedTransport: HTTPTransport {
    private let response: Mutex<Result<HTTPResponse, URLError>>
    private let requests = Mutex(0)

    init(_ response: HTTPResponse) {
        self.response = Mutex(.success(response))
    }

    init(failing error: URLError) {
        response = Mutex(.failure(error))
    }

    var count: Int { requests.withLock { $0 } }

    func respond(with response: HTTPResponse) {
        self.response.withLock { $0 = .success(response) }
    }

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        requests.withLock { $0 += 1 }
        return try response.withLock { $0 }.get()
    }
}
