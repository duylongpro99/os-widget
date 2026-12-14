import Foundation
import os

/// Where sync and Realtime log lines go: `os.Logger` with subsystem `local.oswidget.app`, category
/// `sync`. Lines carry only ids, sequence numbers, status codes and states, never a token or item
/// content. Tests capture the lines instead.
public struct SyncLog: Sendable {
    private let write: @Sendable (String) -> Void

    public init(_ write: @escaping @Sendable (String) -> Void) {
        self.write = write
    }

    public static let system: SyncLog = {
        let logger = Logger(subsystem: "local.oswidget.app", category: "sync")
        return SyncLog { logger.info("\($0, privacy: .public)") }
    }()

    func callAsFunction(_ message: String) {
        write(message)
    }
}

/// Keeps the local store in step with the server (architecture §5).
///
/// One round sends the queued user actions, then fetches: `GET /items` when there is no cursor yet,
/// otherwise `GET /events` page by page from a little before the cursor, announcing the new items once
/// at the end. Sending before fetching, within one round, keeps a fetch from racing an action that is
/// still on its way. A full `GET /items` reconciliation follows the event fetch when the last one is
/// more than six hours old or after a long sleep.
///
/// The first round, every round with a full `GET /items` and the first round after the settings change end
/// by fetching `GET /me`: the account goes to the store (its signal topic drives Realtime) and the
/// Supabase URL and key to `AppConfig`. When the account's timezone differs from the Mac's, `PATCH /me` sets
/// it, so the account's local day follows this Mac. A 401 means this Mac is not linked, or no longer: the
/// store forgets the account and `onUnauthorized` deletes the token.
///
/// Rounds never overlap: a request that arrives during a round makes exactly one more round run after
/// it. A round that fails for lack of network or a server error is retried after 2, 4, 8 … up to 60
/// seconds; any other trigger runs a round straight away.
///
/// A `CircuitBreaker` stops calling a failing server: once it opens, no round runs, whatever triggers
/// it, until its pause ends and one trial round runs; a refused token blocks rounds until the settings
/// change, apart from a trial every 30 minutes. A `RequestBudget` caps the requests: a round that runs
/// out stops before the next request and runs again once a token is back, keeping every queued action.
///
/// After every round the engine works out a `SyncStatus` and publishes it on `statuses`, logging
/// `sync.status` when the state changes.
public actor SyncEngine {
    /// How far before the cursor a fetch starts, to catch events committed out of `seq` order.
    public static let eventLookback: Int64 = 20
    public static let reconcileInterval: TimeInterval = 6 * 60 * 60

    private let api: APIClient
    private let store: ItemStore
    /// Where the Supabase values from `GET /me` go; `nil` keeps them out of `UserDefaults`.
    private let config: AppConfig?
    private let now: @Sendable () -> Date
    private let sleep: @Sendable (Duration) async throws -> Void
    private let log: SyncLog
    private let networkUp: @Sendable () -> Bool
    private let jitter: @Sendable () -> Double
    private let onUnauthorized: @Sendable () -> Void
    private let timeZone: @Sendable () -> String
    private let statusContinuation: AsyncStream<SyncStatus>.Continuation

    /// The status after every round, newest kept when nobody reads. Meant for one reader.
    public nonisolated let statuses: AsyncStream<SyncStatus>
    /// The status after the last round, `nil` until a round gave one.
    public var status: SyncStatus? { tracking.status }
    private var tracking = SyncStatus.Tracking()

    private var running = false
    private var rerunRequested = false
    private var reconcileRequested = false
    /// The next round ends by fetching `GET /me`.
    private var accountDue = true
    private var loggedNotConfigured = false
    private var retryBackoff = ReconnectPolicy(initial: .seconds(2), maximum: .seconds(60))
    /// Bumped by every round, so a retry scheduled before it no longer fires.
    private var retryGeneration = 0
    private var breaker = CircuitBreaker()
    private var budget: RequestBudget

    /// Why a round stopped early.
    private enum RoundStop: Error {
        case api(APIError)
        /// The request budget is spent; a token is back after this many seconds.
        case rateLimited(TimeInterval)
    }

    public init(
        api: APIClient,
        store: ItemStore,
        config: AppConfig? = nil,
        now: @escaping @Sendable () -> Date = { Date() },
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        log: SyncLog = .system,
        networkUp: @escaping @Sendable () -> Bool = { true },
        jitter: @escaping @Sendable () -> Double = CircuitBreaker.randomJitter,
        budget: RequestBudget = RequestBudget(),
        timeZone: @escaping @Sendable () -> String = { TimeZone.current.identifier },
        onUnauthorized: @escaping @Sendable () -> Void = {}
    ) {
        self.timeZone = timeZone
        self.onUnauthorized = onUnauthorized
        self.api = api
        self.store = store
        self.config = config
        self.now = now
        self.sleep = sleep
        self.log = log
        self.networkUp = networkUp
        self.jitter = jitter
        self.budget = budget
        (statuses, statusContinuation) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
    }

    deinit {
        statusContinuation.finish()
    }

    /// Runs a round, or, when one is running, makes one more round run after it and returns at once.
    public func sync() async {
        guard !running else {
            rerunRequested = true
            return
        }
        running = true
        repeat {
            rerunRequested = false
            await round()
        } while rerunRequested
        running = false
    }

    /// Starts `sync()` without waiting for it.
    public nonisolated func trigger() {
        Task { await self.sync() }
    }

    /// Makes the next round reconcile with `GET /items` whatever the time of the last one, for example
    /// after the Mac slept for more than a day.
    public func requestReconcile() {
        reconcileRequested = true
    }

    /// The Worker URL or the token changed: whatever made the server fail or refuse may be fixed, so the
    /// circuit closes and the retry backoff starts over. The caller runs a round after.
    public func settingsChanged() {
        updateBreaker { $0.reset() }
        retryBackoff.reset()
        accountDue = true
    }

    /// The Mac woke from sleep: failures from before the sleep no longer count toward opening the circuit
    /// or toward reporting the server unreachable, so a round failing while the network comes back up
    /// does not raise a warning at once. An open circuit keeps its pause.
    public func didWake() {
        breaker.didWake()
        tracking.failingSince = nil
    }

    /// Runs a round now, as the trial of an open circuit or a blocked token when there is one. For the
    /// "try again now" button.
    public func retryNow() async {
        breaker.allowTrialNow(now: now())
        await sync()
    }

    /// Triggers a round for every signal until the stream ends.
    public func listen(to signal: some ChangeSignal) async {
        for await _ in signal.signals {
            trigger()
        }
    }

    // MARK: - Round

    private func round() async {
        guard api.isConfigured else {
            if !loggedNotConfigured {
                log("sync.not_configured")
                loggedNotConfigured = true
            }
            record(.failure(.notConfigured))
            return
        }
        loggedNotConfigured = false
        var permission = CircuitBreaker.Permission.run
        updateBreaker { permission = $0.permission(now: now()) }
        // While the circuit holds back, the round is skipped: the retry scheduled when it opened runs the
        // trial, which then fetches whatever the skipped triggers were about.
        if case .wait = permission {
            // The status is still published after every round asked for, skipped or not.
            if let status = tracking.status { statusContinuation.yield(status) }
            return
        }
        retryGeneration += 1
        log("sync.start")
        do throws(RoundStop) {
            try await sendQueue()
            let fresh = try await fetchEvents()
            try await reconcileIfDue()
            try await refreshAccountIfDue()
            await announce(fresh)
            retryBackoff.reset()
            updateBreaker { $0.recordSuccess() }
            record(.success)
        } catch {
            switch error {
            case .rateLimited(let wait):
                log("sync.rate_limited wait_ms=\(Int((wait * 1000).rounded(.up)))")
                scheduleRetry(after: .milliseconds(Int((wait * 1000).rounded(.up))))
            case .api(let error):
                if error == .status(401) {
                    // The server does not know this Mac's token: it is not linked, or was unlinked.
                    await store.setAccount(nil)
                    onUnauthorized()
                }
                let networkUp = networkUp()
                updateBreaker {
                    $0.recordFailure(error, retryAfter: error.retryAfter, networkUp: networkUp, now: now(), jitter: jitter())
                }
                handle(error)
                record(.failure(error))
            }
        }
    }

    /// Takes a token from the budget, then makes the call.
    private func request<T>(_ call: () async throws(APIError) -> T) async throws(RoundStop) -> T {
        if let wait = budget.take(now: now()) {
            throw .rateLimited(wait)
        }
        do {
            return try await call()
        } catch {
            throw .api(error)
        }
    }

    // MARK: - Circuit

    /// Changes the breaker and logs `sync.circuit` when its state changed.
    private func updateBreaker(_ change: (inout CircuitBreaker) -> Void) {
        let previous = breaker.state
        change(&breaker)
        guard breaker.state.logName != previous.logName else { return }
        let cooldown = breaker.retryAt.map { max(0, Int($0.timeIntervalSince(now()).rounded())) } ?? 0
        log("sync.circuit state=\(breaker.state.logName) failures=\(breaker.failures) cooldown_s=\(cooldown)")
    }

    // MARK: - Status

    /// Updates the status after a round, logs it when its state changed, and publishes it.
    private func record(_ outcome: SyncStatus.Outcome) {
        let previous = tracking.status
        tracking = SyncStatus.next(current: tracking, outcome: outcome, networkUp: networkUp(), now: now())
        switch breaker.state {
        case .open, .halfOpen:
            // An open circuit is reported at once, whatever the failing stretch has lasted.
            let since = tracking.failingSince ?? now()
            tracking.status = .serverUnreachable(since: since, lastSuccess: tracking.lastSuccess, retryAt: breaker.retryAt)
        case .closed, .authBlocked:
            if case .serverUnreachable(let since, let lastSuccess, _) = tracking.status {
                tracking.status = .serverUnreachable(since: since, lastSuccess: lastSuccess, retryAt: breaker.retryAt)
            }
        }
        guard let status = tracking.status else { return }
        if previous?.logName != status.logName {
            log("sync.status state=\(status.logName)")
        }
        statusContinuation.yield(status)
    }

    /// Fetches `GET /me` when due and stores the account and the Supabase values. Sends the Mac's timezone
    /// when the account has another one; a refused timezone is logged and not retried until the next `/me`.
    private func refreshAccountIfDue() async throws(RoundStop) {
        guard accountDue else { return }
        let me = try await request { () async throws(APIError) in try await api.getMe() }
        accountDue = false
        config?.storeSupabase(url: me.supabaseURL, publishableKey: me.supabasePublishableKey)
        await store.setAccount(me.account)
        let zone = timeZone()
        if let current = me.timezone, current != zone {
            let status = try await request { () async throws(APIError) in try await api.updateTimezone(zone) }
            log("sync.timezone status=\(status)")
        }
    }

    /// Sends the queued actions oldest first. Stops at the first action that cannot be sent now.
    private func sendQueue() async throws(RoundStop) {
        let actions = await store.queue
        for action in actions {
            let status: Int?
            do throws(RoundStop) {
                switch action.operation {
                case .read(let read):
                    status = try await request { () async throws(APIError) in try await api.patchRead(id: action.itemId, read: read) }
                case .delete:
                    status = try await request { () async throws(APIError) in try await api.delete(id: action.itemId) }
                case .known:
                    status = try await request { () async throws(APIError) in try await api.markKnown(id: action.itemId) }
                }
            } catch {
                switch error {
                case .api(.network):
                    status = nil
                case .api(.throttled(let code, _)):
                    // The action stays queued, as for any 429 or 503.
                    log("sync.queue_sent id=\(action.itemId) status=\(code)")
                    throw error
                default:
                    throw error
                }
            }
            let outcome = action.outcome(for: status)
            await store.complete(action, outcome: outcome)
            if let status {
                log("sync.queue_sent id=\(action.itemId) status=\(status)")
            }
            switch outcome {
            case .stop, .retry:
                throw .api(status.map(APIError.status) ?? .network)
            case .done, .rejected:
                continue
            }
        }
    }

    /// Brings the store up to date and returns the ids of the items new in this round, in order.
    private func fetchEvents() async throws(RoundStop) -> [String] {
        guard let cursor = await store.cursor else {
            try await fullSync()
            return []
        }
        var since = max(0, cursor - Self.eventLookback)
        var fresh: [String] = []
        var firstSeq: Int64?
        var lastSeq: Int64?
        while true {
            let from = since
            let events = try await request { () async throws(APIError) in try await api.getEvents(since: from, limit: APIClient.eventPageSize) }
            guard let pageLast = events.map(\.seq).max() else { break }
            let new = await store.apply(events: events)
            for item in new where !fresh.contains(item.id) {
                fresh.append(item.id)
            }
            firstSeq = firstSeq ?? events.map(\.seq).min()
            lastSeq = pageLast
            guard events.count >= APIClient.eventPageSize, pageLast > since else { break }
            since = pageLast
        }
        if let firstSeq, let lastSeq {
            log("sync.applied seq=\(firstSeq)..\(lastSeq) new=\(fresh.count)")
        }
        return fresh
    }

    private func reconcileIfDue() async throws(RoundStop) {
        let lastFullSync = await store.lastFullSyncAt
        let stale = lastFullSync.map { now().timeIntervalSince($0) > Self.reconcileInterval } ?? true
        guard reconcileRequested || stale else { return }
        try await fullSync()
    }

    private func fullSync() async throws(RoundStop) {
        let response = try await request { () async throws(APIError) in try await api.getItems() }
        await store.replaceAll(items: response.items, seq: response.seq)
        reconcileRequested = false
        accountDue = true
        log("sync.reconcile items=\(response.items.count)")
    }

    /// Announces the new items that are still unread and visible after the whole round.
    private func announce(_ ids: [String]) async {
        guard !ids.isEmpty else { return }
        await MainActor.run {
            let wanted = Set(ids)
            store.announce(store.visibleItems.filter { wanted.contains($0.id) && !$0.isRead })
        }
    }

    // MARK: - Failures

    /// Logs a failed round and schedules the next try: the end of the pause while the circuit is open or
    /// the token blocked, otherwise the backoff for a temporary error (no sooner than a `Retry-After`).
    private func handle(_ error: APIError) {
        if error.isAuthFailure {
            log("sync.auth_failed")
        } else if error == .notConfigured {
            log("sync.not_configured")
        } else if !error.isTemporary {
            log("sync.failed reason=\(Self.describe(error))")
        }
        switch breaker.state {
        case .open(let until), .authBlocked(let until):
            scheduleRetry(after: .milliseconds(max(0, Int((until.timeIntervalSince(now()) * 1000).rounded(.up)))))
        case .closed, .halfOpen:
            guard error.isTemporary else { return }
            var delay = retryBackoff.nextDelay()
            if let hold = breaker.holdUntil {
                delay = max(delay, .seconds(Int(hold.timeIntervalSince(now()).rounded(.up))))
            }
            log("sync.retry in=\(delay.components.seconds)s reason=\(Self.describe(error))")
            scheduleRetry(after: delay)
        }
    }

    private func scheduleRetry(after delay: Duration) {
        let generation = retryGeneration
        let sleep = sleep
        // Holding the engine weakly lets it go during a long pause; a retry of a released engine is dropped.
        Task { [weak self] in
            do {
                try await sleep(delay)
            } catch {
                return
            }
            await self?.retryFired(generation: generation)
        }
    }

    private func retryFired(generation: Int) async {
        guard generation == retryGeneration else { return }
        await sync()
    }

    private static func describe(_ error: APIError) -> String {
        switch error {
        case .notConfigured: "not_configured"
        case .network: "network"
        case .status(let code), .throttled(let code, _): "status_\(code)"
        case .decoding: "decoding"
        }
    }
}
