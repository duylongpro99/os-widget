import Foundation
import Testing
@testable import OSWidgetKit

@Suite("Reminder scheduler")
struct ReminderSchedulerTests {
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Saigon")!
        return calendar
    }()

    static let everyDay: Set<Int> = Set(1...7)

    static func date(_ hour: Int, _ minute: Int = 0, second: Int = 0, day: Int = 2) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute, second: second))!
    }

    static func daily(_ hour: Int, _ minute: Int = 0, enabled: Bool = true, title: String = "Uống nước") -> Reminder {
        Reminder(title: title, enabled: enabled, schedule: .daily(hour: hour, minute: minute, weekdays: everyDay))
    }

    static func interval(_ minutes: Int, title: String = "Nhìn xa 6 m") -> Reminder {
        Reminder(title: title, schedule: .activeUse(minutes: minutes))
    }

    static func scheduler(_ reminders: [Reminder], at now: Date, catchUp: Int = 60) -> ReminderScheduler {
        ReminderScheduler(
            reminders: reminders,
            settings: ReminderSettings(breakMinutes: 5, catchUpMinutes: catchUp),
            now: now,
            calendar: calendar
        )
    }

    // MARK: - Active use

    @Test func intervalReminderFiresAfterItsMinutesOfUse() {
        let reminder = Self.interval(20)
        let start = Date(timeIntervalSinceReferenceDate: 1_000)
        var scheduler = Self.scheduler([reminder], at: Self.date(9))
        _ = scheduler.tick(now: Self.date(9), uptime: start, idleSeconds: 0)
        var fires: [ReminderScheduler.Fire] = []
        for step in 1...40 {
            let wall = Self.date(9).addingTimeInterval(TimeInterval(step * 30))
            fires += scheduler.tick(now: wall, uptime: start.addingTimeInterval(TimeInterval(step * 30)), idleSeconds: 2)
            if step == 39 { #expect(fires.isEmpty) }
        }
        #expect(fires == [.init(id: reminder.id, kind: .interval)])
    }

    @Test func wallClockJumpForwardIsNotCountedAsUse() {
        let reminder = Self.interval(20)
        let start = Date(timeIntervalSinceReferenceDate: 1_000)
        var scheduler = Self.scheduler([reminder], at: Self.date(9))
        _ = scheduler.tick(now: Self.date(9), uptime: start, idleSeconds: 0)
        // The system clock moves an hour ahead while only 30 s of uptime pass.
        let fires = scheduler.tick(now: Self.date(10, second: 30), uptime: start.addingTimeInterval(30), idleSeconds: 1)
        #expect(fires.isEmpty)
        #expect(scheduler.activeUse.elapsed(for: reminder.id) == 30)
    }

    @Test func pauseAndResumeReachTheActiveUseClock() {
        let reminder = Self.interval(20)
        let start = Date(timeIntervalSinceReferenceDate: 1_000)
        var scheduler = Self.scheduler([reminder], at: Self.date(9))
        _ = scheduler.tick(now: Self.date(9), uptime: start, idleSeconds: 0)
        _ = scheduler.tick(now: Self.date(9, 10), uptime: start.addingTimeInterval(600), idleSeconds: 0)
        _ = scheduler.pause(.screenLocked, now: Self.date(9, 10), uptime: start.addingTimeInterval(600), idleSeconds: 120)
        #expect(scheduler.activeUse.isPaused)
        // 120 s idle before the lock plus 4 min locked is a 6 min break: the count resets.
        _ = scheduler.resume(.screenLocked, now: Self.date(9, 14), uptime: start.addingTimeInterval(840))
        #expect(!scheduler.activeUse.isPaused)
        #expect(scheduler.activeUse.elapsed(for: reminder.id) == 0)
    }

    @Test func pauseStateStaysUntilEveryReasonEnds() {
        let start = Date(timeIntervalSinceReferenceDate: 1_000)
        var scheduler = Self.scheduler([Self.interval(20)], at: Self.date(9))
        #expect(!scheduler.isPaused)
        _ = scheduler.pause(.screenLocked, now: Self.date(9), uptime: start, idleSeconds: 0)
        _ = scheduler.pause(.systemAsleep, now: Self.date(9), uptime: start, idleSeconds: 0)
        _ = scheduler.tick(now: Self.date(9), uptime: start.addingTimeInterval(15), idleSeconds: 0)
        #expect(scheduler.isPaused)
        _ = scheduler.resume(.systemAsleep, now: Self.date(9, 5), uptime: start.addingTimeInterval(300))
        #expect(scheduler.isPaused)
        _ = scheduler.resume(.screenLocked, now: Self.date(9, 5), uptime: start.addingTimeInterval(300))
        #expect(!scheduler.isPaused)
    }

    @Test func displayWakingWhileLockedKeepsTheCountPausedUntilUnlock() {
        let reminder = Self.interval(20)
        let start = Date(timeIntervalSinceReferenceDate: 1_000)
        var scheduler = Self.scheduler([reminder], at: Self.date(9))
        _ = scheduler.tick(now: Self.date(9), uptime: start, idleSeconds: 0)
        _ = scheduler.tick(now: Self.date(9, 10), uptime: start.addingTimeInterval(600), idleSeconds: 0)
        _ = scheduler.pause(.screenLocked, now: Self.date(9, 10), uptime: start.addingTimeInterval(600), idleSeconds: 0)
        _ = scheduler.pause(.displayAsleep, now: Self.date(9, 11), uptime: start.addingTimeInterval(660), idleSeconds: 60)
        // A bump of the mouse wakes the display at 3 min; the lock screen stays up for 4 more minutes.
        _ = scheduler.resume(.displayAsleep, now: Self.date(9, 13), uptime: start.addingTimeInterval(780))
        #expect(scheduler.activeUse.isPaused)
        _ = scheduler.tick(now: Self.date(9, 15), uptime: start.addingTimeInterval(900), idleSeconds: 120)
        #expect(scheduler.activeUse.elapsed(for: reminder.id) == 600)
        // Unlocked 7 min after the lock: that is a break, so the count starts again.
        _ = scheduler.resume(.screenLocked, now: Self.date(9, 17), uptime: start.addingTimeInterval(1_020))
        #expect(!scheduler.activeUse.isPaused)
        #expect(scheduler.activeUse.elapsed(for: reminder.id) == 0)
    }

    @Test func wakingFromSleepAlsoEndsADisplaySleep() {
        let start = Date(timeIntervalSinceReferenceDate: 1_000)
        var scheduler = Self.scheduler([Self.interval(20)], at: Self.date(9))
        _ = scheduler.pause(.displayAsleep, now: Self.date(9), uptime: start, idleSeconds: 0)
        _ = scheduler.pause(.systemAsleep, now: Self.date(9, 1), uptime: start.addingTimeInterval(60), idleSeconds: 60)
        _ = scheduler.resume(.systemAsleep, now: Self.date(10), uptime: start.addingTimeInterval(3_600))
        #expect(!scheduler.activeUse.isPaused)
    }

    @Test func changedBreakThresholdTakesEffect() {
        var scheduler = Self.scheduler([Self.interval(20)], at: Self.date(9))
        _ = scheduler.update(reminders: scheduler.reminders, settings: ReminderSettings(breakMinutes: 2, catchUpMinutes: 60), now: Self.date(9))
        #expect(scheduler.activeUse.breakThreshold == 120)
    }

    // MARK: - Time of day

    @Test func dailyReminderFiresAtItsTimeOnce() {
        let reminder = Self.daily(14)
        var scheduler = Self.scheduler([reminder], at: Self.date(13))
        #expect(scheduler.checkDaily(now: Self.date(13, 59, second: 59)).isEmpty)
        #expect(scheduler.checkDaily(now: Self.date(14, second: 1)) == [.init(id: reminder.id, kind: .daily)])
        #expect(scheduler.checkDaily(now: Self.date(14, second: 2)).isEmpty)
    }

    @Test func tickAlsoReportsADueDailyReminder() {
        let reminder = Self.daily(14)
        var scheduler = Self.scheduler([reminder], at: Self.date(13, 59, second: 50))
        let fires = scheduler.tick(now: Self.date(14, second: 20), uptime: Date(timeIntervalSinceReferenceDate: 0), idleSeconds: 0)
        #expect(fires == [.init(id: reminder.id, kind: .daily)])
    }

    @Test func nextDailyFireIsTheEarliestEnabledOne() {
        let scheduler = Self.scheduler([Self.daily(15), Self.daily(14, 30), Self.daily(14, enabled: false), Self.interval(20)], at: Self.date(13))
        #expect(scheduler.nextDailyFire(after: Self.date(13)) == Self.date(14, 30))
        #expect(Self.scheduler([Self.interval(20)], at: Self.date(13)).nextDailyFire(after: Self.date(13)) == nil)
    }

    @Test func fireMissedWhileAsleepIsCaughtUpWithinTheWindow() {
        let reminder = Self.daily(14)
        var scheduler = Self.scheduler([reminder], at: Self.date(13, 50))
        #expect(scheduler.checkDaily(now: Self.date(14, 45)) == [.init(id: reminder.id, kind: .daily)])
    }

    @Test func fireOlderThanTheWindowIsSkipped() {
        var scheduler = Self.scheduler([Self.daily(14)], at: Self.date(13, 50))
        #expect(scheduler.checkDaily(now: Self.date(15, 1)).isEmpty)
        #expect(scheduler.checkDaily(now: Self.date(15, 2)).isEmpty)
    }

    @Test func catchUpOffSkipsAMissedFireButALateTimerStillFires() {
        let reminder = Self.daily(14)
        var asleep = Self.scheduler([reminder], at: Self.date(13, 50), catchUp: 0)
        #expect(asleep.checkDaily(now: Self.date(14, 5)).isEmpty)
        var late = Self.scheduler([reminder], at: Self.date(13, 50), catchUp: 0)
        #expect(late.checkDaily(now: Self.date(14, second: 10)) == [.init(id: reminder.id, kind: .daily)])
    }

    @Test func catchUpOffSkipsATimeMissedWhileAsleepEvenByAFewSeconds() {
        let reminder = Self.daily(14)
        var scheduler = Self.scheduler([reminder], at: Self.date(13, 50), catchUp: 0)
        #expect(scheduler.pause(.systemAsleep, now: Self.date(13, 55), uptime: .distantPast, idleSeconds: 0).isEmpty)
        #expect(scheduler.resume(.systemAsleep, now: Self.date(14, second: 30), uptime: .distantPast).isEmpty)
        #expect(scheduler.checkDaily(now: Self.date(14, second: 31)).isEmpty)
    }

    @Test func checkBeforeTheWakeNoticeArrivesIsStillAWake() {
        let reminder = Self.daily(14)
        var scheduler = Self.scheduler([reminder], at: Self.date(13, 50), catchUp: 0)
        _ = scheduler.pause(.systemAsleep, now: Self.date(13, 55), uptime: .distantPast, idleSeconds: 0)
        // The daily timer runs right after the Mac wakes, before the wake notification.
        #expect(scheduler.checkDaily(now: Self.date(14, second: 20)).isEmpty)
        #expect(scheduler.resume(.systemAsleep, now: Self.date(14, second: 21), uptime: .distantPast).isEmpty)
    }

    @Test func wakeCatchesUpATimeMissedWhileAsleepWithinTheWindowOnce() {
        let reminder = Self.daily(14)
        var scheduler = Self.scheduler([reminder], at: Self.date(13, 50))
        _ = scheduler.pause(.systemAsleep, now: Self.date(13, 55), uptime: .distantPast, idleSeconds: 0)
        #expect(scheduler.resume(.systemAsleep, now: Self.date(14, 40), uptime: .distantPast) == [.init(id: reminder.id, kind: .daily)])
        #expect(scheduler.checkDaily(now: Self.date(14, 41)).isEmpty)
    }

    @Test func goingToSleepFiresATimeJustReached() {
        let reminder = Self.daily(14)
        var scheduler = Self.scheduler([reminder], at: Self.date(13, 59, second: 50), catchUp: 0)
        #expect(scheduler.pause(.systemAsleep, now: Self.date(14, second: 2), uptime: .distantPast, idleSeconds: 0) == [.init(id: reminder.id, kind: .daily)])
    }

    @Test func noCatchUpForTimesBeforeTheAppStarted() {
        var scheduler = Self.scheduler([Self.daily(14)], at: Self.date(14, 10))
        #expect(scheduler.checkDaily(now: Self.date(14, 11)).isEmpty)
    }

    @Test func clockSetBackwardsFiresNothingThenFiresAgainAtTheTime() {
        let reminder = Self.daily(14)
        var scheduler = Self.scheduler([reminder], at: Self.date(14, 30))
        #expect(scheduler.checkDaily(now: Self.date(13, 30)).isEmpty)
        #expect(scheduler.checkDaily(now: Self.date(14, second: 5)) == [.init(id: reminder.id, kind: .daily)])
    }

    @Test func disabledDailyReminderNeverFires() {
        var scheduler = Self.scheduler([Self.daily(14, enabled: false)], at: Self.date(13))
        #expect(scheduler.checkDaily(now: Self.date(14, second: 1)).isEmpty)
    }

    // MARK: - Edits

    @Test func newReminderDoesNotFireForATimeAlreadyPassed() {
        var scheduler = Self.scheduler([], at: Self.date(13))
        let added = Self.daily(14)
        #expect(scheduler.update(reminders: [added], settings: .default, now: Self.date(14, 30)).isEmpty)
        #expect(scheduler.checkDaily(now: Self.date(14, 31)).isEmpty)
        #expect(scheduler.nextDailyFire(after: Self.date(14, 31)) == Self.date(14, day: 3))
    }

    @Test func updateReturnsAFireDueBeforeTheEditForAReminderStillThere() {
        let reminder = Self.daily(14)
        let other = Self.daily(16)
        var scheduler = Self.scheduler([reminder, other], at: Self.date(13, 59, second: 50))
        var edited = other
        edited.title = "Đi bộ"
        let fires = scheduler.update(reminders: [reminder, edited], settings: .default, now: Self.date(14, second: 1))
        #expect(fires == [.init(id: reminder.id, kind: .daily)])
    }

    @Test func updateDropsADueFireOfADeletedOrDisabledReminder() {
        let deleted = Self.daily(14)
        var disabled = Self.daily(14, title: "Tắt")
        var scheduler = Self.scheduler([deleted, disabled], at: Self.date(13, 59, second: 50))
        disabled.enabled = false
        #expect(scheduler.update(reminders: [disabled], settings: .default, now: Self.date(14, second: 1)).isEmpty)
    }

    @Test func editedIntervalReminderStartsAtZero() {
        var reminder = Self.interval(20)
        let start = Date(timeIntervalSinceReferenceDate: 1_000)
        var scheduler = Self.scheduler([reminder], at: Self.date(9))
        _ = scheduler.tick(now: Self.date(9), uptime: start, idleSeconds: 0)
        _ = scheduler.tick(now: Self.date(9, 5), uptime: start.addingTimeInterval(300), idleSeconds: 0)
        #expect(scheduler.activeUse.elapsed(for: reminder.id) == 300)
        reminder.text = "20-20-20"
        _ = scheduler.update(reminders: [reminder], settings: scheduler.settings, now: Self.date(9, 5))
        #expect(scheduler.activeUse.elapsed(for: reminder.id) == 0)
    }

    // MARK: - Summary text

    @Test func intervalSummary() {
        #expect(Schedule.activeUse(minutes: 20).summary == "Mỗi 20 phút dùng máy")
    }

    @Test(arguments: [
        (Set([2, 3, 4, 5, 6]), "14:00 · T2–T6"),
        (Set(1...7), "14:00 · Hằng ngày"),
        (Set([7, 1]), "14:00 · T7, CN"),
        (Set([2, 4, 6]), "14:00 · T2, T4, T6"),
        (Set([2, 3]), "14:00 · T2, T3"),
        (Set([3, 4, 5, 6, 7, 1]), "14:00 · T3–CN"),
        (Set([2, 3, 4, 6, 1]), "14:00 · T2–T4, T6, CN"),
    ])
    func dailySummary(weekdays: Set<Int>, expected: String) {
        #expect(Schedule.daily(hour: 14, minute: 0, weekdays: weekdays).summary == expected)
    }

    @Test func dailySummaryPadsTheTime() {
        #expect(Schedule.daily(hour: 7, minute: 5, weekdays: [1]).summary == "07:05 · CN")
    }
}
