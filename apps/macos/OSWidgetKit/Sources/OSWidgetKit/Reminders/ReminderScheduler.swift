import Foundation

/// Decides which reminders fire, for the app's runner, which owns the timers and system notifications.
///
/// It works on two time bases. `now` is the wall clock, used for time-of-day reminders. `uptime` is a
/// monotonic clock that keeps running while the Mac sleeps and ignores changes to the system clock; the
/// active-use count runs on it, so setting the clock forward never counts as use.
///
/// Time-of-day reminders fire for every scheduled time in `(lastDailyCheck, now]` that is at most the
/// catch-up window old, once each. A time found later than that, such as one passed while the Mac slept,
/// is skipped. While awake, a time found within `onTimeSeconds` always fires, so a timer that ran a little
/// late still fires with catch-up off; a time passed while asleep fires only within the catch-up window.
public struct ReminderScheduler: Sendable {
    public enum Kind: String, Sendable {
        case interval
        case daily
    }

    public struct Fire: Equatable, Sendable {
        public var id: Reminder.ID
        public var kind: Kind

        public init(id: Reminder.ID, kind: Kind) {
            self.id = id
            self.kind = kind
        }
    }

    /// Why the active-use count is paused.
    public enum PauseReason: Hashable, Sendable {
        case screenLocked
        case displayAsleep
        case systemAsleep

        public var name: String {
            switch self {
            case .screenLocked: "screenLocked"
            case .displayAsleep: "displayAsleep"
            case .systemAsleep: "systemAsleep"
            }
        }
    }

    /// A time-of-day fire this late at the check is still on time, whatever the catch-up window.
    public static let onTimeSeconds: TimeInterval = 60

    public private(set) var reminders: [Reminder]
    public private(set) var settings: ReminderSettings
    public private(set) var activeUse: ActiveUseClock
    /// The last wall-clock moment checked for time-of-day fires. Times at or before it never fire again.
    public private(set) var lastDailyCheck: Date
    private let calendar: Calendar
    private var pauseReasons: Set<PauseReason> = []

    /// Whether any reason is still pausing the active-use count.
    public var isPaused: Bool { !pauseReasons.isEmpty }

    /// Whether the screen lock is the only reason the active-use count is paused.
    public var isPausedOnlyByLock: Bool { pauseReasons == [.screenLocked] }

    /// The names of the reasons pausing the count, sorted, for the log.
    public var pauseReasonNames: [String] { pauseReasons.map(\.name).sorted() }

    /// Starts with no use counted and no time-of-day fire before `now`: the app does not catch up times
    /// that passed while it was not running.
    public init(reminders: [Reminder], settings: ReminderSettings, now: Date, calendar: Calendar = .autoupdatingCurrent) {
        self.reminders = reminders
        self.settings = settings
        self.calendar = calendar
        activeUse = ActiveUseClock(settings: settings)
        // Nothing is counted before the first tick, so the moment the reminders are added does not matter.
        activeUse.setReminders(reminders, at: .distantPast)
        lastDailyCheck = now
    }

    /// Takes new reminders or thresholds. First returns the time-of-day fires that were due up to `now`
    /// under the previous reminders, for those that are still enabled time-of-day reminders; a new or
    /// edited reminder then fires only at its times after `now`. An edited or newly enabled interval
    /// reminder starts from zero and counts only use after `uptime`.
    public mutating func update(reminders: [Reminder], settings: ReminderSettings, now: Date, uptime: Date) -> [Fire] {
        let due = dailyDue(now: now)
        self.reminders = reminders
        self.settings = settings
        activeUse.apply(settings)
        activeUse.setReminders(reminders, at: uptime)
        let stillDaily = Set(dailyReminders.map(\.id))
        return due.filter { stillDaily.contains($0.id) }
    }

    /// The periodic check: counts use since the last tick, then returns the interval reminders that
    /// reached their interval followed by the time-of-day reminders that are due.
    public mutating func tick(now: Date, uptime: Date, idleSeconds: TimeInterval) -> [Fire] {
        activeUse.tick(at: uptime, idleSeconds: idleSeconds)
        let interval = activeUse.due(at: uptime).map { Fire(id: $0, kind: .interval) }
        return interval + dailyDue(now: now)
    }

    /// The screen locked or slept, or the Mac is going to sleep. `idleSeconds` is the input idle time now.
    /// The count stays paused until every reason has ended, so a display that wakes while the screen is
    /// still locked does not count the lock screen as use.
    ///
    /// Going to sleep first returns the time-of-day fires due up to `now`; until the wake, a time found
    /// late is treated as missed while asleep and fires only within the catch-up window.
    public mutating func pause(_ reason: PauseReason, now: Date, uptime: Date, idleSeconds: TimeInterval) -> [Fire] {
        let due = reason == .systemAsleep && !pauseReasons.contains(.systemAsleep) ? dailyDue(now: now) : []
        pauseReasons.insert(reason)
        activeUse.pause(at: uptime, idleSeconds: idleSeconds)
        return due
    }

    /// The screen unlocked or woke, or the Mac woke. Waking from sleep also ends a display sleep, so a
    /// missed display-wake notice cannot leave the count paused.
    ///
    /// Waking returns the time-of-day fires missed while asleep that are within the catch-up window.
    public mutating func resume(_ reason: PauseReason, now: Date, uptime: Date) -> [Fire] {
        let due = reason == .systemAsleep && pauseReasons.contains(.systemAsleep) ? dailyDue(now: now) : []
        pauseReasons.remove(reason)
        if reason == .systemAsleep { pauseReasons.remove(.displayAsleep) }
        if pauseReasons.isEmpty { activeUse.resume(at: uptime) }
        return due
    }

    /// The time-of-day reminders due at `now`: for the daily timer, on wake and when the clock changes.
    public mutating func checkDaily(now: Date) -> [Fire] {
        dailyDue(now: now)
    }

    /// The earliest time-of-day fire strictly after `date` among the enabled reminders, or `nil`.
    public func nextDailyFire(after date: Date) -> Date? {
        dailyReminders.compactMap { DailySchedule.nextFire(after: date, schedule: $0.schedule, calendar: calendar) }.min()
    }

    private var dailyReminders: [Reminder] {
        reminders.filter { reminder in
            guard reminder.enabled, case .daily = reminder.schedule else { return false }
            return true
        }
    }

    private mutating func dailyDue(now: Date) -> [Fire] {
        // A late timer is not a missed fire, but a time passed while asleep is, however recent.
        let asleep = pauseReasons.contains(.systemAsleep)
        let grace = asleep ? settings.catchUpSeconds : max(settings.catchUpSeconds, Self.onTimeSeconds)
        let due = dailyReminders.filter { reminder in
            DailySchedule.missedFire(
                lastCheck: lastDailyCheck,
                now: now,
                schedule: reminder.schedule,
                graceSeconds: grace,
                calendar: calendar
            ) != nil
        }
        lastDailyCheck = now
        return due.map { Fire(id: $0.id, kind: .daily) }
    }
}
