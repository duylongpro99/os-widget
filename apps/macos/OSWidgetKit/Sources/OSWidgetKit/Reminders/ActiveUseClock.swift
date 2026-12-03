import CoreGraphics
import Foundation

/// Counts active use of this Mac for every enabled interval reminder.
///
/// The app feeds it: `tick(at:idleSeconds:)` from a short timer, `pause(at:)` and `resume(at:)` when the
/// screen locks or the Mac sleeps and comes back. Time between ticks counts as use while the input idle
/// time stays below `breakThreshold`; a short pause in input is still use. An idle stretch or a pause of
/// at least `breakThreshold` is a break and resets every count to zero. Each reminder keeps its own count
/// since its last fire or reset; `due(at:)` returns the ones that reached their interval and restarts
/// them. A reminder that is new, newly enabled or edited starts at zero and counts only use after the
/// moment it was given to `setReminders`.
public struct ActiveUseClock: Sendable, Equatable {
    /// Idle or paused at least this long is a break. May change while running; the next tick or resume
    /// uses the new value.
    public var breakThreshold: TimeInterval

    public private(set) var isPaused = false

    private var tracked: [Reminder.ID: Tracked] = [:]
    /// Ids in the order given to `setReminders`, so `due` is stable.
    private var order: [Reminder.ID] = []
    /// The last moment counted up to, while running.
    private var countedUntil: Date?
    /// Whether the last tick saw use, so `due(at:)` may count on to its own time.
    private var lastTickWasActive = false
    private var pausedAt: Date?

    private struct Tracked: Sendable, Equatable {
        var reminder: Reminder
        var interval: TimeInterval
        var elapsed: TimeInterval = 0
        /// The moment a new or changed reminder was added, until the count passes it: use before it is
        /// not this reminder's.
        var countsFrom: Date?
    }

    public init(breakThreshold: TimeInterval = ReminderSettings.default.breakSeconds) {
        self.breakThreshold = breakThreshold
    }

    public init(settings: ReminderSettings) {
        self.init(breakThreshold: settings.breakSeconds)
    }

    /// Takes the break threshold from `settings`.
    public mutating func apply(_ settings: ReminderSettings) {
        breakThreshold = settings.breakSeconds
    }

    /// Tracks the enabled interval reminders among `reminders`. One already tracked and unchanged keeps
    /// its count; a new or changed one starts at zero and counts only use after `now`; the others are
    /// forgotten.
    public mutating func setReminders(_ reminders: [Reminder], at now: Date) {
        var next: [Reminder.ID: Tracked] = [:]
        var nextOrder: [Reminder.ID] = []
        for reminder in reminders where reminder.enabled {
            guard case .activeUse(let minutes) = reminder.schedule, next[reminder.id] == nil else { continue }
            if let existing = tracked[reminder.id], existing.reminder == reminder {
                next[reminder.id] = existing
            } else {
                next[reminder.id] = Tracked(reminder: reminder, interval: TimeInterval(minutes * 60), countsFrom: now)
            }
            nextOrder.append(reminder.id)
        }
        tracked = next
        order = nextOrder
    }

    /// How many interval reminders are being counted.
    public var trackedCount: Int { tracked.count }

    /// The largest count among the tracked reminders, 0 when there are none.
    public var maxElapsed: TimeInterval { tracked.values.map(\.elapsed).max() ?? 0 }

    /// Seconds of use counted for a tracked reminder, or `nil` when it is not tracked.
    public func elapsed(for id: Reminder.ID) -> TimeInterval? {
        tracked[id]?.elapsed
    }

    /// Records the time since the previous tick as use unless the user has been idle for at least
    /// `breakThreshold`, which resets every count instead. The first tick after such a break counts
    /// only from the last input. Ignored while paused.
    public mutating func tick(at now: Date, idleSeconds: TimeInterval) {
        guard !isPaused else { return }
        if idleSeconds >= breakThreshold {
            resetAll()
            lastTickWasActive = false
        } else {
            if !lastTickWasActive, let since = countedUntil {
                // Back from a break: use starts at the last input, not at the previous tick.
                countedUntil = max(since, now.addingTimeInterval(-idleSeconds))
            }
            count(until: now)
            lastTickWasActive = true
        }
        countedUntil = now
    }

    /// The screen locked or the Mac went to sleep. Time up to `now` counts as use when the last tick did.
    /// `idleSeconds` is the input idle time at `now`: the break runs from the last input, so idle before a
    /// display sleep or lock adds to the paused time when `resume` measures it against `breakThreshold`.
    public mutating func pause(at now: Date, idleSeconds: TimeInterval = 0) {
        guard !isPaused else { return }
        if lastTickWasActive { count(until: now) }
        isPaused = true
        pausedAt = now.addingTimeInterval(-max(0, idleSeconds))
        countedUntil = nil
        lastTickWasActive = false
    }

    /// The screen unlocked or the Mac woke. A break of at least `breakThreshold`, from the last input before
    /// the pause, resets every count.
    public mutating func resume(at now: Date) {
        guard isPaused else { return }
        if let pausedAt, now.timeIntervalSince(pausedAt) >= breakThreshold { resetAll() }
        isPaused = false
        pausedAt = nil
        countedUntil = now
        lastTickWasActive = true
    }

    /// The tracked reminders whose count reached their interval, in the order given to `setReminders`.
    /// Their counts restart at zero. Use since the last tick counts when that tick saw use.
    public mutating func due(at now: Date) -> [Reminder.ID] {
        if !isPaused, lastTickWasActive {
            count(until: now)
            countedUntil = max(countedUntil ?? now, now)
        }
        var fired: [Reminder.ID] = []
        for id in order {
            guard var entry = tracked[id], entry.elapsed >= entry.interval else { continue }
            entry.elapsed = 0
            tracked[id] = entry
            fired.append(id)
        }
        return fired
    }

    private mutating func count(until now: Date) {
        guard let countedUntil else { return }
        guard now > countedUntil else { return }
        for id in order {
            guard var entry = tracked[id] else { continue }
            let from = max(countedUntil, entry.countsFrom ?? countedUntil)
            if now > from { entry.elapsed += now.timeIntervalSince(from) }
            if let start = entry.countsFrom, now >= start { entry.countsFrom = nil }
            tracked[id] = entry
        }
    }

    private mutating func resetAll() {
        for id in order { tracked[id]?.elapsed = 0 }
    }

    /// Seconds since the last keyboard, mouse or trackpad input in this login session. Works inside App
    /// Sandbox with no permission prompt. The any-input event type is `~0`; `CGEventType.null` (0) is a
    /// different value that does not track input.
    public static func systemIdleSeconds() -> TimeInterval {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInputEventType)
    }

    static let anyInputEventType = CGEventType(rawValue: ~0)!
}
