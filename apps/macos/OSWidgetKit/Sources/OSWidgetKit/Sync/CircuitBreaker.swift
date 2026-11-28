import Foundation

/// Decides whether a sync round may call the server, so a failing Worker or Supabase is not called
/// again and again.
///
/// - `closed`: every round runs. Rounds that fail in a row with a temporary error (no response, 408,
///   429, 5xx) while the Mac has a network path are counted; the `failureThreshold`-th opens the
///   circuit. A 429 or 503 with `Retry-After` also holds rounds back for that long, below the threshold.
/// - `open`: no round calls the server until the pause ends. The k-th opening in a row (k from 0)
///   pauses `min(30 s × 2^k, 15 min)` times a jitter factor in [0.8, 1.2]; a `Retry-After` makes the
///   pause at least that long, up to 15 min.
/// - `halfOpen`: once the pause is over, one ordinary round runs as a trial. Success closes the circuit
///   and starts k over; a counted failure opens it again with k + 1.
/// - `authBlocked`: the server refused the token (401, 403). No round runs until the settings change,
///   except one trial every 30 minutes in case the token was rotated back on the Worker.
///
/// The type is pure: the time and the jitter factor are passed in.
public struct CircuitBreaker: Sendable, Equatable {
    public static let failureThreshold = 5
    public static let baseCooldown: TimeInterval = 30
    public static let maximumCooldown: TimeInterval = 15 * 60
    public static let authRetryInterval: TimeInterval = 30 * 60
    public static let jitterRange: ClosedRange<Double> = 0.8...1.2

    public enum State: Sendable, Equatable {
        case closed
        case open(until: Date)
        case halfOpen
        case authBlocked(until: Date)

        /// The state's name in the `sync.circuit` log line.
        public var logName: String {
            switch self {
            case .closed: "closed"
            case .open: "open"
            case .halfOpen: "half_open"
            case .authBlocked: "auth_blocked"
            }
        }
    }

    /// What a round about to start may do.
    public enum Permission: Sendable, Equatable {
        /// Run as usual.
        case run
        /// Run as the one trial of an open or blocked circuit.
        case trial
        /// Do not call the server before `until`.
        case wait(until: Date)
    }

    public private(set) var state: State = .closed
    /// Rounds failed in a row with a counted error, trials included.
    public private(set) var failures = 0
    /// Openings in a row since the last success (the k of the pause).
    public private(set) var openings = 0
    /// Set while closed by a `Retry-After` below the threshold: no round before this time.
    public private(set) var holdUntil: Date?
    /// The state before the trial now running, to fall back on when the trial proves nothing.
    private var trialOf: State?

    public init() {}

    /// The random jitter factor the app uses.
    public static func randomJitter() -> Double {
        Double.random(in: jitterRange)
    }

    /// The pause of the `openings`-th opening, before any `Retry-After`.
    public static func cooldown(openings: Int, jitter: Double) -> TimeInterval {
        let doubled = baseCooldown * pow(2, Double(min(openings, 30)))
        return min(doubled, maximumCooldown) * jitter
    }

    /// True for the failures that count toward opening the circuit: temporary errors while the Mac has a
    /// network path. A failure without a path says nothing about the server, and a 404 or an unreadable
    /// body is an answer, not a server that is down.
    public static func counts(_ error: APIError, networkUp: Bool) -> Bool {
        networkUp && error.isTemporary
    }

    /// Whether a round may call the server at `now`. Moves an open or blocked circuit whose pause is
    /// over to its trial.
    public mutating func permission(now: Date) -> Permission {
        switch state {
        case .closed:
            if let holdUntil, now < holdUntil { return .wait(until: holdUntil) }
            holdUntil = nil
            return .run
        case .open(let until):
            guard now >= until else { return .wait(until: until) }
            trialOf = state
            state = .halfOpen
            return .trial
        case .halfOpen:
            return .trial
        case .authBlocked(let until):
            guard now >= until else { return .wait(until: until) }
            trialOf = state
            return .trial
        }
    }

    /// A round succeeded: the circuit closes and the next opening pauses 30 s again.
    public mutating func recordSuccess() {
        self = CircuitBreaker()
    }

    /// A round failed with `error`. `retryAfter` is the server's `Retry-After`, in seconds, when the error
    /// carried one.
    public mutating func recordFailure(
        _ error: APIError, retryAfter: TimeInterval? = nil, networkUp: Bool, now: Date, jitter: Double
    ) {
        let wasTrial = trialOf != nil
        trialOf = nil
        if error.isAuthFailure {
            failures = 0
            holdUntil = nil
            state = .authBlocked(until: now.addingTimeInterval(Self.authRetryInterval))
            return
        }
        guard Self.counts(error, networkUp: networkUp) else {
            // The server answered or was never reached: no evidence it is down. A trial ends the pause.
            if wasTrial {
                state = .closed
                failures = 0
            }
            return
        }
        if wasTrial, case .halfOpen = state {
            failures += 1
            openings += 1
            open(retryAfter: retryAfter, now: now, jitter: jitter)
            return
        }
        state = .closed
        failures += 1
        if failures >= Self.failureThreshold {
            open(retryAfter: retryAfter, now: now, jitter: jitter)
        } else if let retryAfter {
            holdUntil = now.addingTimeInterval(min(retryAfter, Self.maximumCooldown))
        }
    }

    /// The settings changed: whatever went wrong may be fixed, so the circuit closes.
    public mutating func reset() {
        self = CircuitBreaker()
    }

    /// The Mac woke from sleep: failures counted before it no longer say anything about the server. An
    /// open or blocked circuit keeps its pause.
    public mutating func didWake() {
        guard state == .closed else { return }
        failures = 0
    }

    /// The operator asked to try again: an open or blocked circuit's trial may run at once.
    public mutating func allowTrialNow(now: Date) {
        switch state {
        case .open: state = .open(until: now)
        case .authBlocked: state = .authBlocked(until: now)
        case .closed: holdUntil = nil
        case .halfOpen: break
        }
    }

    /// When the next round may call the server, while it may not.
    public var retryAt: Date? {
        switch state {
        case .open(let until), .authBlocked(let until): until
        case .closed: holdUntil
        case .halfOpen: nil
        }
    }

    private mutating func open(retryAfter: TimeInterval?, now: Date, jitter: Double) {
        var pause = Self.cooldown(openings: openings, jitter: jitter)
        if let retryAfter {
            pause = max(pause, min(retryAfter, Self.maximumCooldown))
        }
        holdUntil = nil
        state = .open(until: now.addingTimeInterval(pause))
    }
}
