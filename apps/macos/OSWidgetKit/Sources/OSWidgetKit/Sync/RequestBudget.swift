import Foundation

/// A token bucket for requests to the Worker: up to `capacity` requests in a burst, then one more every
/// `refillInterval`. Every HTTP request takes one token. The type is pure: the time is passed in.
public struct RequestBudget: Sendable, Equatable {
    public static let defaultCapacity = 20
    public static let defaultRefillInterval: TimeInterval = 6

    public let capacity: Int
    public let refillInterval: TimeInterval
    private var tokens: Int
    /// When the next token starts to build up; `nil` until the first request. Whole tokens are added,
    /// so the arithmetic stays exact.
    private var refillFrom: Date?

    public init(capacity: Int = defaultCapacity, refillInterval: TimeInterval = defaultRefillInterval) {
        self.capacity = capacity
        self.refillInterval = refillInterval
        tokens = capacity
    }

    /// Takes a token at `now` and returns `nil`, or, when none is left, takes nothing and returns how long
    /// until the next one.
    public mutating func take(now: Date) -> TimeInterval? {
        refill(now: now)
        if tokens > 0 {
            tokens -= 1
            return nil
        }
        let elapsed = max(0, now.timeIntervalSince(refillFrom ?? now))
        return refillInterval - elapsed
    }

    private mutating func refill(now: Date) {
        guard let from = refillFrom, tokens < capacity else {
            // A full bucket builds nothing up: the next token starts from now.
            refillFrom = now
            return
        }
        // A microsecond of slack absorbs the rounding of `Date` arithmetic.
        let elapsed = now.timeIntervalSince(from) + 1e-6
        guard elapsed >= refillInterval else { return }
        let periods = Int((elapsed / refillInterval).rounded(.down))
        tokens = min(capacity, tokens + periods)
        refillFrom = tokens == capacity ? now : from.addingTimeInterval(Double(periods) * refillInterval)
    }
}
