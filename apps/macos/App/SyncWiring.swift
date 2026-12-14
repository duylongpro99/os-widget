import Foundation
import Observation
import OSWidgetKit
import Synchronization

/// The sync status the menu bar icon, the status menu and the item list show. `nil` until the first
/// round reported one.
@MainActor
@Observable
final class SyncStatusModel {
    private(set) var status: SyncStatus?

    func update(_ status: SyncStatus) {
        // Setting an equal value would still notify observers.
        if self.status != status {
            self.status = status
        }
    }
}

/// Connects the sync engine to the app environment: the API client reads the Worker URL and the
/// Keychain token on every call, the Realtime socket reads the Supabase URL and key on every connect and
/// joins the topic of the account in the store, and system events, user actions and Realtime signals
/// trigger sync rounds. The popup needs no wiring:
/// it observes the store's announcements. The engine's status after each round lands in `status`.
@MainActor
enum SyncWiring {
    private static var runtime: SyncRuntime?
    static let status = SyncStatusModel()

    static func start(env: AppEnvironment) {
        guard runtime == nil else { return }
        let runtime = SyncRuntime(env: env, status: status)
        runtime.start()
        self.runtime = runtime
    }

    /// Runs a round now, even while the client holds back because the server failed or refused the
    /// token. For the "Thử lại ngay" button.
    static func retryNow() {
        runtime?.retryNow()
    }

    /// The client the running sync uses, for the account calls of the settings and the sign-in code.
    static var api: APIClient? {
        runtime?.api
    }

    /// The device token or the Worker URL may have changed outside the settings fields (linking or
    /// unlinking this Mac): syncs, and reconnects Realtime when needed, as after saving the settings.
    static func settingsChanged() {
        runtime?.settingsMayHaveChanged()
    }

    /// A client that reads the Worker URL and the Keychain token on every call.
    static func makeAPIClient(config: AppConfig, tokenStore: KeychainTokenStore) -> APIClient {
        APIClient(credentials: {
            guard let workerURL = config.workerURL,
                  let token = try? tokenStore.read(), !token.isEmpty
            else { return nil }
            return ServerCredentials(workerURL: workerURL, clientToken: token)
        })
    }
}

/// Everything that must stay alive while the app syncs.
@MainActor
private final class SyncRuntime {
    /// A sleep longer than this may have outlived the 30 days of kept events, so the next round
    /// reconciles with `GET /items`.
    static let longSleep: TimeInterval = 24 * 60 * 60

    let api: APIClient
    private let config: AppConfig
    private let tokenStore: KeychainTokenStore
    private let store: ItemStore
    /// The account's signal topic, read by the Realtime socket on every connect.
    private let topic: SignalTopic
    private let engine: SyncEngine
    private let realtime: RealtimeSignal
    private let queueWatcher: QueueWatcher
    private let network: NetworkState
    private let status: SyncStatusModel
    private var systemTriggers: SystemTriggers?
    private var listenTask: Task<Void, Never>?
    private var statusTask: Task<Void, Never>?
    private var defaultsObserver: NSObjectProtocol?
    private var settings: SyncSettings

    init(env: AppEnvironment, status: SyncStatusModel) {
        let config = env.config
        let tokenStore = env.tokenStore
        self.status = status
        self.config = config
        self.tokenStore = tokenStore
        store = env.store
        settings = Self.currentSettings(config: config, tokenStore: tokenStore)

        let api = SyncWiring.makeAPIClient(config: config, tokenStore: tokenStore)
        self.api = api
        let network = NetworkState()
        self.network = network
        let engine = SyncEngine(
            api: api, store: env.store, config: config, networkUp: { network.isUp },
            // The server no longer knows this token: forget it, so Settings asks to link again.
            onUnauthorized: { try? tokenStore.delete() }
        )
        self.engine = engine
        let topic = SignalTopic(env.store.account?.signalTopic)
        self.topic = topic
        realtime = RealtimeSignal(topic: { topic.value }, connect: {
            guard let supabaseURL = config.supabaseURL,
                  let key = config.supabasePublishableKey,
                  let url = RealtimeSignal.socketURL(supabaseURL: supabaseURL, publishableKey: key)
            else { return nil }
            return URLSessionWebSocket(url: url)
        })
        queueWatcher = QueueWatcher(store: env.store) { engine.trigger() }
    }

    func start() {
        let engine = engine
        let realtime = realtime

        listenTask = Task { await engine.listen(to: realtime) }
        // Holding the stream rather than the engine lets the loop end when the engine goes away.
        let status = status
        let statuses = engine.statuses
        statusTask = Task {
            // Every round publishes a status, and a failing round under the warning threshold or a round the
            // circuit holds back republishes the last `ok`; only a newer success time is a round that succeeded.
            var lastSuccess: Date?
            for await update in statuses {
                status.update(update)
                if case .ok(let at) = update, at != lastSuccess {
                    lastSuccess = at
                    await realtime.syncSucceeded()
                }
            }
        }
        Task { await realtime.start() }
        observeAccount()
        queueWatcher.start()

        let triggers = SystemTriggers(
            network: network,
            onSync: { engine.trigger() },
            onWillSleep: { Task { await realtime.stop() } },
            onDidWake: { slept in
                Task {
                    if slept > Self.longSleep {
                        await engine.requestReconcile()
                    }
                    await engine.didWake()
                    await realtime.start()
                    await engine.sync()
                }
            }
        )
        triggers.start()
        systemTriggers = triggers

        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.settingsMayHaveChanged() }
        }

        engine.trigger()
    }

    func retryNow() {
        let engine = engine
        Task { await engine.retryNow() }
    }

    private func observeAccount() {
        withObservationTracking {
            _ = store.account
        } onChange: { [weak self] in
            Task { @MainActor in self?.accountChanged() }
        }
    }

    /// Reconnects Realtime when the account's topic changed: to the new topic, or not at all when this
    /// Mac is no longer linked.
    private func accountChanged() {
        // Tracking fires once per registration, so register again first.
        observeAccount()
        let current = store.account?.signalTopic
        guard topic.replace(with: current) else { return }
        let realtime = realtime
        Task {
            await realtime.stop()
            if current != nil {
                await realtime.start()
            }
        }
    }

    /// Syncs when a server setting changed, reconnecting Realtime first when its URL or key changed. The
    /// Keychain posts no notification, so linking and unlinking this Mac call this through
    /// `SyncWiring.settingsChanged()`.
    fileprivate func settingsMayHaveChanged() {
        let current = Self.currentSettings(config: config, tokenStore: tokenStore)
        let change = settings.change(to: current)
        // A new Worker URL or token may fix what made the server fail or refuse, so the circuit closes.
        let serverChanged = settings.workerURL != current.workerURL || settings.clientToken != current.clientToken
        settings = current
        let engine = engine
        let realtime = realtime
        switch change {
        case .none:
            return
        case .sync:
            Task {
                await engine.settingsChanged()
                await engine.sync()
            }
        case .reconnectAndSync:
            Task {
                if serverChanged {
                    await engine.settingsChanged()
                }
                await realtime.stop()
                await realtime.start()
                await engine.sync()
            }
        }
    }

    private static func currentSettings(config: AppConfig, tokenStore: KeychainTokenStore) -> SyncSettings {
        SyncSettings(
            workerURL: config.workerURL,
            clientToken: try? tokenStore.read(),
            supabaseURL: config.supabaseURL,
            publishableKey: config.supabasePublishableKey
        )
    }
}

/// The signal topic the Realtime socket joins, shared between the main actor that sets it and the socket
/// that reads it on every connect.
private final class SignalTopic: Sendable {
    private let stored: Mutex<String?>

    init(_ value: String?) {
        stored = Mutex(value)
    }

    var value: String? {
        stored.withLock { $0 }
    }

    /// Sets `value`; true when it differs from the previous one.
    func replace(with value: String?) -> Bool {
        stored.withLock { current in
            guard current != value else { return false }
            current = value
            return true
        }
    }
}
