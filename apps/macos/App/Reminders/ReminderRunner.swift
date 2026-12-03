import AppKit
import Observation
import OSWidgetKit
import os

/// Fires the reminders defined on this Mac while the app runs. `ReminderScheduler` decides what fires;
/// this class owns the timers and system notifications that feed it, and turns each fire into the
/// reminder's row in the item store, which shows the popup through the store's announcement.
///
/// A 30-second timer counts active use and also checks time-of-day reminders. A second timer is set for
/// the next time-of-day fire so it lands on time, and is set again after every fire, on wake, and when
/// the clock or the time zone changes. Locking, display sleep and system sleep pause the active-use
/// count; it runs again once each of them has ended. Should an unlock notice be lost, the session's lock
/// state ends the lock pause on a later tick (`LockFallback`). Changes made in Settings apply at once.
@MainActor
final class ReminderRunner {
    static let tickInterval: TimeInterval = 30

    private let store: ItemStore
    private let reminders: ReminderStore
    private var scheduler: ReminderScheduler
    /// The reminders last given to the scheduler, to find edited and deleted ones.
    private var known: [Reminder]
    private var tickTimer: Timer?
    private var dailyTimer: Timer?
    private var observers: [(center: NotificationCenter, token: NSObjectProtocol)] = []
    /// Keeps App Nap from stretching the tick timer while an interval reminder counts use: a late tick
    /// would count the whole gap as use.
    private var activity: NSObjectProtocol?
    private let uptimeOrigin = ContinuousClock.now
    private var lastTickUptime: Date?
    private var pausedSinceLastTick = false
    /// Ends a lock pause whose unlock notice never came, from the session's lock state.
    private var lockFallback = LockFallback()
    private var tickCount = 0
    /// A heartbeat line is kept in the log on every this-many-th tick; the others are debug only.
    private static let heartbeatEvery = 10
    private let log = Logger(subsystem: "local.oswidget.app", category: "reminder")

    init(env: AppEnvironment) {
        store = env.store
        reminders = env.reminders
        known = env.reminders.reminders
        scheduler = ReminderScheduler(reminders: known, settings: env.reminders.settings, now: Date())
    }

    isolated deinit {
        tickTimer?.invalidate()
        dailyTimer?.invalidate()
        for observer in observers {
            observer.center.removeObserver(observer.token)
        }
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
    }

    /// Starts the timers, the system observers and the observation of the reminder store. Calling it
    /// again does nothing.
    func start() {
        guard tickTimer == nil else { return }
        let workspace = NSWorkspace.shared.notificationCenter
        observe(workspace, NSWorkspace.willSleepNotification) { $0.pause(.systemAsleep) }
        observe(workspace, NSWorkspace.screensDidSleepNotification) { $0.pause(.displayAsleep) }
        observe(DistributedNotificationCenter.default(), Notification.Name("com.apple.screenIsLocked")) { $0.pause(.screenLocked) }
        observe(workspace, NSWorkspace.didWakeNotification) { $0.resume(.systemAsleep) }
        observe(workspace, NSWorkspace.screensDidWakeNotification) { $0.resume(.displayAsleep) }
        observe(DistributedNotificationCenter.default(), Notification.Name("com.apple.screenIsUnlocked")) { $0.resume(.screenLocked) }
        // The active-use count runs on uptime, which a clock change does not move; time-of-day fires
        // follow the wall clock and are checked and set again.
        observe(.default, .NSSystemClockDidChange) { $0.checkDaily() }
        observe(.default, .NSSystemTimeZoneDidChange) { $0.checkDaily() }

        let timer = Timer(timeInterval: Self.tickInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = 5
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer

        observeReminders()
        updateActivity()
        tick()
        scheduleDailyTimer()
    }

    // MARK: - Feeding the scheduler

    private func tick() {
        let uptime = uptime()
        if let last = lastTickUptime, !pausedSinceLastTick, uptime.timeIntervalSince(last) > 3 * Self.tickInterval {
            log.info("reminder.tick_late gap_s=\(Int(uptime.timeIntervalSince(last)), privacy: .public)")
        }
        lastTickUptime = uptime
        let onlyLock = scheduler.isPausedOnlyByLock
        if lockFallback.check(onlyLockPauses: onlyLock, screenLocked: onlyLock ? LockFallback.sessionScreenLocked() : nil) {
            log.info("reminder.resume_fallback reason=screenLocked")
            resume(.screenLocked)
        }
        // A tick that runs while paused, such as one between willSleep and the sleep itself, must not
        // clear the flag: the first tick after the wake would then report the sleep as a late tick.
        pausedSinceLastTick = scheduler.isPaused
        fire(scheduler.tick(now: Date(), uptime: uptime, idleSeconds: ActiveUseClock.systemIdleSeconds()))
        tickCount += 1
        let heartbeat = ReminderDiagnostics.heartbeatLine(scheduler: scheduler)
        if tickCount % Self.heartbeatEvery == 0 {
            log.info("\(heartbeat, privacy: .public)")
        } else {
            log.debug("\(heartbeat, privacy: .public)")
        }
    }

    private func pause(_ reason: ReminderScheduler.PauseReason) {
        pausedSinceLastTick = true
        let idle = ActiveUseClock.systemIdleSeconds()
        fire(scheduler.pause(reason, now: Date(), uptime: uptime(), idleSeconds: idle))
        let line = ReminderDiagnostics.pauseLine(reason: reason.name, reasons: scheduler.pauseReasonNames, idleSeconds: idle)
        log.info("\(line, privacy: .public)")
    }

    /// Also checks time-of-day reminders, since a wake is when a fire missed while asleep is caught up.
    private func resume(_ reason: ReminderScheduler.PauseReason) {
        fire(scheduler.resume(reason, now: Date(), uptime: uptime()))
        let line = ReminderDiagnostics.resumeLine(
            reason: reason.name,
            reasons: scheduler.pauseReasonNames,
            counting: ReminderDiagnostics.isCounting(scheduler)
        )
        log.info("\(line, privacy: .public)")
        checkDaily()
    }

    private func checkDaily() {
        fire(scheduler.checkDaily(now: Date()))
        scheduleDailyTimer()
    }

    private func scheduleDailyTimer() {
        dailyTimer?.invalidate()
        dailyTimer = nil
        guard let fireDate = scheduler.nextDailyFire(after: Date()) else { return }
        let timer = Timer(fire: fireDate, interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkDaily() }
        }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        dailyTimer = timer
    }

    /// Seconds on a clock that runs on through sleep and ignores changes to the system clock, as a `Date`
    /// so `ActiveUseClock` can measure it. Only differences between two values mean anything.
    private func uptime() -> Date {
        let (seconds, attoseconds) = (ContinuousClock.now - uptimeOrigin).components
        return Date(timeIntervalSinceReferenceDate: TimeInterval(seconds) + TimeInterval(attoseconds) / 1e18)
    }

    // MARK: - Reminder store

    private func observeReminders() {
        withObservationTracking {
            _ = reminders.reminders
            _ = reminders.settings
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.observeReminders()
                self?.remindersChanged()
            }
        }
    }

    /// Applies an add, edit, enable, disable, delete or threshold change. An edited reminder's row takes
    /// its new title and text; a deleted reminder's row goes away.
    private func remindersChanged() {
        let current = reminders.reminders
        for change in ReminderDiagnostics.changes(from: known, settings: scheduler.settings, to: current, settings: reminders.settings) {
            let line = ReminderDiagnostics.line(for: change)
            log.info("\(line, privacy: .public)")
        }
        let due = scheduler.update(reminders: current, settings: reminders.settings, now: Date(), uptime: uptime())
        let byID = Dictionary(uniqueKeysWithValues: current.map { ($0.id, $0) })
        for old in known {
            guard let new = byID[old.id] else {
                store.removeReminderItem(id: old.id)
                continue
            }
            if new.title != old.title || new.text != old.text {
                store.updateReminderItem(id: new.id, title: new.title, text: new.text)
            }
        }
        known = current
        fire(due)
        updateActivity()
        scheduleDailyTimer()
    }

    private func updateActivity() {
        let counting = known.contains { reminder in
            guard reminder.enabled, case .activeUse = reminder.schedule else { return false }
            return true
        }
        if counting, activity == nil {
            activity = ProcessInfo.processInfo.beginActivity(
                options: .userInitiatedAllowingIdleSystemSleep,
                reason: "Counting active use for reminders"
            )
        } else if !counting, let current = activity {
            ProcessInfo.processInfo.endActivity(current)
            activity = nil
        }
    }

    // MARK: - Firing

    /// Upserts the row of each reminder that fired, all in one store change, so reminders due on the same
    /// tick reach the popup as one announcement. The log carries no title or text.
    private func fire(_ fires: [ReminderScheduler.Fire]) {
        var due: [Reminder] = []
        for fire in fires {
            guard let reminder = reminders.reminder(id: fire.id), reminder.enabled else { continue }
            due.append(reminder)
            log.info("reminder.fired kind=\(fire.kind.rawValue, privacy: .public) id=\(reminder.id.uuidString.lowercased(), privacy: .public)")
        }
        store.fireReminders(due)
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name, _ action: @escaping @MainActor (ReminderRunner) -> Void) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                action(self)
            }
        }
        observers.append((center, token))
    }
}
