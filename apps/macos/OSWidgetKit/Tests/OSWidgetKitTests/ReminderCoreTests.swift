import Foundation
import Testing
@testable import OSWidgetKit

@Suite("Reminder core")
struct ReminderCoreTests {
    static func interval(_ minutes: Int, title: String = "Nhìn xa 6 m") -> Reminder {
        Reminder(title: title, schedule: .activeUse(minutes: minutes))
    }

    // MARK: - Validation

    @Suite("Reminder validation")
    struct Validation {
        @Test func validReminderHasTrimmedTitle() throws {
            let reminder = try Reminder.validated(title: "  Nhìn xa 6 m \n", schedule: .activeUse(minutes: 20)).get()
            #expect(reminder.title == "Nhìn xa 6 m")
            #expect(reminder.enabled)
            #expect(reminder.text.isEmpty)
        }

        @Test func emptyTitleIsRejected() {
            #expect(Reminder.validated(title: " \n ", schedule: .activeUse(minutes: 20)) == .failure(.emptyTitle))
        }

        @Test func titleWithNewlineIsRejected() {
            #expect(Reminder.validated(title: "a\nb", schedule: .activeUse(minutes: 20)) == .failure(.multilineTitle))
        }

        @Test(arguments: [0, -1, 481])
        func intervalOutOfRangeIsRejected(minutes: Int) {
            #expect(Reminder.validated(title: "x", schedule: .activeUse(minutes: minutes)) == .failure(.intervalOutOfRange))
        }

        @Test(arguments: [1, 480])
        func intervalBoundsAreAccepted(minutes: Int) {
            #expect(Schedule.activeUse(minutes: minutes).validationError == nil)
        }

        @Test func dailyChecksTimeAndWeekdays() {
            #expect(Schedule.daily(hour: 9, minute: 0, weekdays: []).validationError == .noWeekdays)
            #expect(Schedule.daily(hour: 24, minute: 0, weekdays: [2]).validationError == .timeOutOfRange)
            #expect(Schedule.daily(hour: 9, minute: 60, weekdays: [2]).validationError == .timeOutOfRange)
            #expect(Schedule.daily(hour: 9, minute: 0, weekdays: [0]).validationError == .weekdayOutOfRange)
            #expect(Schedule.daily(hour: 9, minute: 0, weekdays: [8]).validationError == .weekdayOutOfRange)
            #expect(Schedule.daily(hour: 0, minute: 59, weekdays: [1, 7]).validationError == nil)
        }

        @Test func everyErrorHasAMessage() {
            let errors: [ReminderValidationError] = [.emptyTitle, .multilineTitle, .intervalOutOfRange, .timeOutOfRange, .noWeekdays, .weekdayOutOfRange]
            #expect(errors.allSatisfy { !$0.message.isEmpty })
        }

        @Test func settingsAreClamped() {
            #expect(ReminderSettings(breakMinutes: 0, catchUpMinutes: -5) == ReminderSettings(breakMinutes: 1, catchUpMinutes: 0))
            #expect(ReminderSettings(breakMinutes: 61, catchUpMinutes: 241) == ReminderSettings(breakMinutes: 60, catchUpMinutes: 240))
            #expect(ReminderSettings.default.breakSeconds == 300)
            #expect(ReminderSettings.default.catchUpSeconds == 3600)
        }
    }

    // MARK: - Active-use clock

    @Suite("Active-use clock")
    struct Clock {
        let start = TestData.now

        /// Ticks every 30 s from `from` (exclusive) to `to` (inclusive) seconds after `start`, with the idle
        /// time `idle(t)` at each tick.
        func run(_ clock: inout ActiveUseClock, from: Int, to: Int, idle: (Int) -> TimeInterval = { _ in 0 }) {
            for t in stride(from: from + 30, through: to, by: 30) {
                clock.tick(at: start.addingTimeInterval(TimeInterval(t)), idleSeconds: idle(t))
            }
        }

        func at(_ t: Int) -> Date { start.addingTimeInterval(TimeInterval(t)) }

        func started(_ reminders: [Reminder], threshold: TimeInterval = 300) -> ActiveUseClock {
            var clock = ActiveUseClock(breakThreshold: threshold)
            clock.setReminders(reminders, at: start)
            clock.tick(at: start, idleSeconds: 0)
            return clock
        }

        @Test func intervalFiresAtExactlyItsMinutesOfUse() {
            let reminder = ReminderCoreTests.interval(20)
            var clock = started([reminder])
            run(&clock, from: 0, to: 1170)
            #expect(clock.due(at: at(1170)).isEmpty)
            run(&clock, from: 1170, to: 1200)
            #expect(clock.due(at: at(1200)) == [reminder.id])
            #expect(clock.elapsed(for: reminder.id) == 0)
            #expect(clock.due(at: at(1200)).isEmpty)
        }

        @Test func dueCountsUseSinceAnActiveTick() {
            let reminder = ReminderCoreTests.interval(1)
            var clock = started([reminder])
            #expect(clock.due(at: at(59)).isEmpty)
            #expect(clock.due(at: at(60)) == [reminder.id])
        }

        @Test func idleShorterThanTheBreakStillCounts() {
            let reminder = ReminderCoreTests.interval(20)
            var clock = started([reminder])
            // Active for 10 minutes, then no input for 4 minutes, then active again.
            run(&clock, from: 0, to: 840) { t in t > 600 ? TimeInterval(t - 600) : 0 }
            #expect(clock.elapsed(for: reminder.id) == 840)
            run(&clock, from: 840, to: 1200)
            #expect(clock.due(at: at(1200)) == [reminder.id])
        }

        @Test func idleAsLongAsTheBreakResets() {
            let reminder = ReminderCoreTests.interval(20)
            var clock = started([reminder])
            // Active for 10 minutes, then no input until the idle time reaches exactly 5 minutes.
            run(&clock, from: 0, to: 900) { t in t > 600 ? TimeInterval(t - 600) : 0 }
            #expect(clock.elapsed(for: reminder.id) == 0)
            // The user returns at 901 s; use counts from then, so the fire comes 20 minutes later.
            run(&clock, from: 900, to: 930) { _ in 29 }
            #expect(clock.elapsed(for: reminder.id) == 29)
            run(&clock, from: 930, to: 2100)
            #expect(clock.due(at: at(2100)).isEmpty)
            run(&clock, from: 2100, to: 2130)
            #expect(clock.due(at: at(2130)) == [reminder.id])
        }

        @Test func pauseAsLongAsTheBreakResets() {
            let reminder = ReminderCoreTests.interval(20)
            var clock = started([reminder])
            run(&clock, from: 0, to: 600)
            clock.pause(at: at(610))
            #expect(clock.isPaused)
            clock.resume(at: at(910))
            #expect(!clock.isPaused)
            #expect(clock.elapsed(for: reminder.id) == 0)
        }

        @Test func shortPauseKeepsTheCountButNotThePausedTime() {
            let reminder = ReminderCoreTests.interval(20)
            var clock = started([reminder])
            run(&clock, from: 0, to: 600)
            clock.pause(at: at(610))
            clock.tick(at: at(630), idleSeconds: 0)
            clock.resume(at: at(909))
            #expect(clock.elapsed(for: reminder.id) == 610)
            clock.tick(at: at(939), idleSeconds: 0)
            #expect(clock.elapsed(for: reminder.id) == 640)
        }

        @Test func idleBeforeALockCountsTowardTheBreak() {
            let reminder = ReminderCoreTests.interval(20)
            var clock = started([reminder])
            // Active for 10 minutes, no input for 2 minutes, then the display sleeps for 3 minutes.
            run(&clock, from: 0, to: 720) { t in t > 600 ? TimeInterval(t - 600) : 0 }
            clock.pause(at: at(720), idleSeconds: 120)
            clock.resume(at: at(900))
            #expect(clock.elapsed(for: reminder.id) == 0)
        }

        @Test func idleBeforeAShortLockStillCountsAsUse() {
            let reminder = ReminderCoreTests.interval(20)
            var clock = started([reminder])
            run(&clock, from: 0, to: 720) { t in t > 600 ? TimeInterval(t - 600) : 0 }
            clock.pause(at: at(720), idleSeconds: 120)
            clock.resume(at: at(899))
            #expect(clock.elapsed(for: reminder.id) == 720)
        }

        @Test func remindersWithDifferentIntervalsKeepSeparateCounts() {
            let short = ReminderCoreTests.interval(1, title: "short")
            let long = ReminderCoreTests.interval(3, title: "long")
            var clock = started([short, long])
            var fires: [Reminder.ID: Int] = [:]
            for t in stride(from: 30, through: 360, by: 30) {
                clock.tick(at: at(t), idleSeconds: 0)
                for id in clock.due(at: at(t)) { fires[id, default: 0] += 1 }
            }
            #expect(fires[short.id] == 6)
            #expect(fires[long.id] == 2)
        }

        @Test func editedOrNewlyEnabledReminderStartsAtZero() {
            let kept = ReminderCoreTests.interval(20, title: "kept")
            var edited = ReminderCoreTests.interval(20, title: "edited")
            var toggled = ReminderCoreTests.interval(20, title: "toggled")
            var clock = started([kept, edited, toggled])
            run(&clock, from: 0, to: 300)

            edited.schedule = .activeUse(minutes: 30)
            toggled.enabled = false
            clock.setReminders([kept, edited, toggled], at: at(300))
            #expect(clock.elapsed(for: kept.id) == 300)
            #expect(clock.elapsed(for: edited.id) == 0)
            #expect(clock.elapsed(for: toggled.id) == nil)

            run(&clock, from: 300, to: 360)
            toggled.enabled = true
            clock.setReminders([kept, edited, toggled], at: at(360))
            #expect(clock.elapsed(for: toggled.id) == 0)
            #expect(clock.elapsed(for: edited.id) == 60)
        }

        @Test func reminderAddedBetweenTicksCountsOnlyUseAfterItWasAdded() {
            let kept = ReminderCoreTests.interval(20, title: "kept")
            let added = ReminderCoreTests.interval(1, title: "added")
            var clock = started([kept])
            run(&clock, from: 0, to: 60)
            clock.setReminders([kept, added], at: at(75))
            clock.tick(at: at(90), idleSeconds: 0)
            #expect(clock.elapsed(for: added.id) == 15)
            #expect(clock.elapsed(for: kept.id) == 90)
            // A one-minute reminder added at 75 s fires on the first tick at or after 135 s, not at 120 s.
            #expect(clock.due(at: at(90)).isEmpty)
            clock.tick(at: at(120), idleSeconds: 0)
            #expect(clock.due(at: at(120)).isEmpty)
            clock.tick(at: at(150), idleSeconds: 0)
            #expect(clock.due(at: at(150)) == [added.id])
            #expect(clock.elapsed(for: kept.id) == 150)
        }

        @Test func reminderEditedWhilePausedCountsFromTheResume() {
            var edited = ReminderCoreTests.interval(20, title: "edited")
            var clock = started([edited])
            run(&clock, from: 0, to: 60)
            clock.pause(at: at(70))
            edited.schedule = .activeUse(minutes: 30)
            clock.setReminders([edited], at: at(80))
            clock.resume(at: at(100))
            clock.tick(at: at(120), idleSeconds: 0)
            #expect(clock.elapsed(for: edited.id) == 20)
        }

        @Test func removedReminderIsNeverDue() {
            let removed = ReminderCoreTests.interval(1, title: "removed")
            let kept = ReminderCoreTests.interval(1, title: "kept")
            var clock = started([removed, kept])
            run(&clock, from: 0, to: 90)
            clock.setReminders([kept], at: at(90))
            #expect(clock.due(at: at(90)) == [kept.id])
            #expect(clock.elapsed(for: removed.id) == nil)
        }

        @Test func clockSetBackwardsCountsNoNegativeTime() {
            let reminder = ReminderCoreTests.interval(20)
            var clock = started([reminder])
            run(&clock, from: 0, to: 600)
            // The system clock goes back one hour; counting resumes from the new time.
            clock.tick(at: at(-3000), idleSeconds: 0)
            #expect(clock.elapsed(for: reminder.id) == 600)
            clock.tick(at: at(-2970), idleSeconds: 0)
            #expect(clock.elapsed(for: reminder.id) == 630)
        }

        @Test func dailyRemindersAreNotTracked() {
            let daily = Reminder(title: "d", schedule: .daily(hour: 9, minute: 0, weekdays: [2]))
            var clock = started([daily])
            run(&clock, from: 0, to: 600)
            #expect(clock.elapsed(for: daily.id) == nil)
            #expect(clock.due(at: at(600)).isEmpty)
        }

        @Test func changedBreakThresholdAppliesToTheNextIdleStretch() {
            let reminder = ReminderCoreTests.interval(20)
            var clock = started([reminder])
            // Two minutes idle does not reset with the default threshold.
            run(&clock, from: 0, to: 420) { t in t > 300 ? TimeInterval(t - 300) : 0 }
            #expect(clock.elapsed(for: reminder.id) == 420)

            clock.apply(ReminderSettings(breakMinutes: 2, catchUpMinutes: 60))
            #expect(clock.breakThreshold == 120)
            run(&clock, from: 420, to: 720) { t in t > 600 ? TimeInterval(t - 600) : 0 }
            #expect(clock.elapsed(for: reminder.id) == 0)
        }

        @Test func anyInputEventTypeIsAllOnes() {
            #expect(ActiveUseClock.anyInputEventType.rawValue == UInt32.max)
        }
    }

    // MARK: - Daily schedule

    @Suite("Daily schedule")
    struct Daily {
        static func calendar(_ identifier: String) -> Calendar {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: identifier)!
            return calendar
        }

        let saigon = Daily.calendar("Asia/Saigon")
        let berlin = Daily.calendar("Europe/Berlin")

        func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0, in calendar: Calendar) -> Date {
            calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
        }

        func utc(_ text: String) -> Date { ServerJSON.parseDate(text)! }

        /// Monday, Wednesday and Friday at 09:00.
        let weekdays = Schedule.daily(hour: 9, minute: 0, weekdays: [2, 4, 6])

        @Test func nextFireSkipsDaysNotChosen() {
            // 2026-12-04 is a Friday.
            let fridayAfter = date(2026, 12, 4, 10, in: saigon)
            #expect(DailySchedule.nextFire(after: fridayAfter, schedule: weekdays, calendar: saigon) == date(2026, 12, 7, 9, in: saigon))
            let mondayBefore = date(2026, 12, 7, 8, 59, in: saigon)
            #expect(DailySchedule.nextFire(after: mondayBefore, schedule: weekdays, calendar: saigon) == date(2026, 12, 7, 9, in: saigon))
        }

        @Test func nextFireIsStrictlyAfterTheGivenDate() {
            let mondayNine = date(2026, 12, 7, 9, in: saigon)
            #expect(DailySchedule.nextFire(after: mondayNine, schedule: weekdays, calendar: saigon) == date(2026, 12, 9, 9, in: saigon))
        }

        @Test func intervalScheduleHasNoNextFire() {
            #expect(DailySchedule.nextFire(after: TestData.now, schedule: .activeUse(minutes: 20), calendar: saigon) == nil)
        }

        @Test func saigonKeepsLocalTimeWhileEuropeChangesClocks() {
            // Every day at 02:30 across the weekend Europe moves to summer time; Saigon has no DST.
            let daily = Schedule.daily(hour: 2, minute: 30, weekdays: Set(1...7))
            let saturday = date(2026, 3, 28, 12, in: saigon)
            #expect(DailySchedule.nextFire(after: saturday, schedule: daily, calendar: saigon) == utc("2026-03-28T19:30:00Z"))
            let sunday = date(2026, 3, 29, 12, in: saigon)
            #expect(DailySchedule.nextFire(after: sunday, schedule: daily, calendar: saigon) == utc("2026-03-29T19:30:00Z"))
        }

        @Test func berlinTimeSkippedBySpringForwardFiresAfterTheGap() {
            // 2026-03-29 02:00 CET jumps to 03:00 CEST, so 02:30 does not exist that Sunday.
            let sundays = Schedule.daily(hour: 2, minute: 30, weekdays: [1])
            let saturday = date(2026, 3, 28, 12, in: berlin)
            #expect(DailySchedule.nextFire(after: saturday, schedule: sundays, calendar: berlin) == utc("2026-03-29T01:00:00Z"))
        }

        @Test func berlinKeepsWallClockTimeAcrossSpringForward() {
            let daily = Schedule.daily(hour: 9, minute: 0, weekdays: Set(1...7))
            let saturdayNine = date(2026, 3, 28, 9, in: berlin)
            #expect(saturdayNine == utc("2026-03-28T08:00:00Z"))
            #expect(DailySchedule.nextFire(after: saturdayNine, schedule: daily, calendar: berlin) == utc("2026-03-29T07:00:00Z"))
        }

        @Test func berlinTimeRepeatedByFallBackFiresOnce() {
            // 2026-10-25 03:00 CEST goes back to 02:00 CET, so 02:30 happens twice.
            let sundays = Schedule.daily(hour: 2, minute: 30, weekdays: [1])
            let saturday = date(2026, 10, 24, 12, in: berlin)
            let first = DailySchedule.nextFire(after: saturday, schedule: sundays, calendar: berlin)
            #expect(first == utc("2026-10-25T00:30:00Z"))
            let next = DailySchedule.nextFire(after: first!, schedule: sundays, calendar: berlin)
            #expect(next == utc("2026-11-01T01:30:00Z"))
        }

        // MARK: Missed fires

        let sevenDaily = Schedule.daily(hour: 7, minute: 0, weekdays: Set(1...7))

        @Test func missedFireWithinTheGraceIsReturned() {
            let lastCheck = date(2026, 12, 2, 6, in: saigon)
            let now = date(2026, 12, 2, 7, 30, in: saigon)
            #expect(DailySchedule.missedFire(lastCheck: lastCheck, now: now, schedule: sevenDaily, graceSeconds: 3600, calendar: saigon) == date(2026, 12, 2, 7, in: saigon))
        }

        @Test func missedFireExactlyAtTheGraceIsReturned() {
            let lastCheck = date(2026, 12, 2, 6, in: saigon)
            let now = date(2026, 12, 2, 8, in: saigon)
            #expect(DailySchedule.missedFire(lastCheck: lastCheck, now: now, schedule: sevenDaily, graceSeconds: 3600, calendar: saigon) == date(2026, 12, 2, 7, in: saigon))
        }

        @Test func missedFireOneMinutePastTheGraceIsNotReturned() {
            let lastCheck = date(2026, 12, 2, 6, in: saigon)
            let now = date(2026, 12, 2, 8, 1, in: saigon)
            #expect(DailySchedule.missedFire(lastCheck: lastCheck, now: now, schedule: sevenDaily, graceSeconds: 3600, calendar: saigon) == nil)
        }

        @Test func graceZeroNeverCatchesUp() {
            let lastCheck = date(2026, 12, 2, 6, in: saigon)
            let now = date(2026, 12, 2, 7, in: saigon)
            #expect(DailySchedule.missedFire(lastCheck: lastCheck, now: now, schedule: sevenDaily, graceSeconds: 0, calendar: saigon) == nil)
        }

        @Test func missedFireReturnsOnlyTheMostRecent() {
            let every = Schedule.daily(hour: 7, minute: 0, weekdays: Set(1...7))
            let lastCheck = date(2026, 11, 30, 6, in: saigon)
            let now = date(2026, 12, 2, 7, 10, in: saigon)
            #expect(DailySchedule.missedFire(lastCheck: lastCheck, now: now, schedule: every, graceSeconds: 4 * 3600, calendar: saigon) == date(2026, 12, 2, 7, in: saigon))
        }

        @Test func fireAtTheLastCheckIsNotMissed() {
            let lastCheck = date(2026, 12, 2, 7, in: saigon)
            let now = date(2026, 12, 2, 7, 30, in: saigon)
            #expect(DailySchedule.missedFire(lastCheck: lastCheck, now: now, schedule: sevenDaily, graceSeconds: 3600, calendar: saigon) == nil)
        }

        @Test func missedFireOnADayNotChosenIsNotReturned() {
            // 2026-12-02 is a Wednesday; this schedule is Mondays only.
            let mondays = Schedule.daily(hour: 7, minute: 0, weekdays: [2])
            let lastCheck = date(2026, 12, 2, 6, in: saigon)
            let now = date(2026, 12, 2, 7, 30, in: saigon)
            #expect(DailySchedule.missedFire(lastCheck: lastCheck, now: now, schedule: mondays, graceSeconds: 3600, calendar: saigon) == nil)
        }
    }

    // MARK: - Store

    @Suite("Reminder store")
    @MainActor
    struct Store {
        @Test func remindersAndSettingsSurviveARestart() throws {
            let dir = TempStoreDirectory()
            defer { dir.remove() }
            let store = ReminderStore(location: dir.location)
            let interval = ReminderCoreTests.interval(20)
            let daily = Reminder(title: "Uống nước", text: "**2** ly", schedule: .daily(hour: 9, minute: 30, weekdays: [6, 2]))
            try store.add(interval)
            try store.add(daily)
            store.setEnabled(id: interval.id, false)
            store.setSettings(ReminderSettings(breakMinutes: 7, catchUpMinutes: 0))

            let reloaded = ReminderStore(location: dir.location)
            #expect(reloaded.reminders == store.reminders)
            #expect(reloaded.reminders.map(\.id) == [interval.id, daily.id])
            #expect(reloaded.reminder(id: interval.id)?.enabled == false)
            #expect(reloaded.settings == ReminderSettings(breakMinutes: 7, catchUpMinutes: 0))
        }

        @Test func fileHasTheDocumentedShape() throws {
            let dir = TempStoreDirectory()
            defer { dir.remove() }
            let store = ReminderStore(location: dir.location)
            let id = try #require(UUID(uuidString: "6E2C1B0A-0000-4000-8000-000000000001"))
            try store.add(Reminder(id: id, title: "t", schedule: .daily(hour: 9, minute: 5, weekdays: [6, 2])))

            let data = try Data(contentsOf: dir.url.appending(path: ReminderStore.fileName))
            let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
            #expect(json["version"] as? Int == 1)
            let settings = try #require(json["settings"] as? [String: Int])
            #expect(settings == ["break_minutes": 5, "catch_up_minutes": 60])
            let reminders = try #require(json["reminders"] as? [[String: Any]])
            let schedule = try #require(reminders.first?["schedule"] as? [String: Any])
            #expect(schedule["type"] as? String == "daily")
            #expect(schedule["weekdays"] as? [Int] == [2, 6])
            #expect(reminders.first?["id"] as? String == id.uuidString)
        }

        @Test func missingSettingsGiveTheDefaults() throws {
            let dir = TempStoreDirectory()
            defer { dir.remove() }
            try write(#"{"version": 1, "reminders": []}"#, to: dir)
            #expect(ReminderStore(location: dir.location).settings == .default)
        }

        @Test func oneCorruptEntryIsDroppedNotTheFile() throws {
            let dir = TempStoreDirectory()
            defer { dir.remove() }
            try write("""
            {"version": 1, "settings": {"break_minutes": 10},
             "reminders": [
              {"id": "6E2C1B0A-0000-4000-8000-000000000001", "title": "ok", "text": "", "enabled": true,
               "schedule": {"type": "active_use", "minutes": 20}},
              {"id": "6E2C1B0A-0000-4000-8000-000000000002", "title": "zero", "enabled": true,
               "schedule": {"type": "active_use", "minutes": 0}},
              {"id": "6E2C1B0A-0000-4000-8000-000000000003", "title": "future", "enabled": true,
               "schedule": {"type": "cron", "expression": "* * * * *"}},
              {"id": "not-a-uuid", "title": "bad id", "schedule": {"type": "active_use", "minutes": 5}},
              {"id": "6E2C1B0A-0000-4000-8000-000000000005", "title": "daily",
               "schedule": {"type": "daily", "hour": 7, "minute": 0, "weekdays": [1]}}
             ]}
            """, to: dir)
            let store = ReminderStore(location: dir.location)
            #expect(store.reminders.map(\.title) == ["ok", "daily"])
            #expect(store.settings == ReminderSettings(breakMinutes: 10, catchUpMinutes: 60))
        }

        @Test func unreadableFileStartsEmpty() throws {
            let dir = TempStoreDirectory()
            defer { dir.remove() }
            try write("not json", to: dir)
            let store = ReminderStore(location: dir.location)
            #expect(store.reminders.isEmpty)
            #expect(store.settings == .default)
        }

        @Test func invalidReminderIsNotStored() {
            let store = ReminderStore(location: nil)
            #expect(throws: ReminderValidationError.emptyTitle) {
                try store.add(Reminder(title: "", schedule: .activeUse(minutes: 20)))
            }
            #expect(store.reminders.isEmpty)
        }

        @Test func updateRemoveAndToggle() throws {
            let store = ReminderStore(location: nil)
            var reminder = ReminderCoreTests.interval(20)
            try store.add(reminder)

            reminder.title = "  Đứng dậy  "
            reminder.schedule = .activeUse(minutes: 45)
            try store.update(reminder)
            #expect(store.reminders == [Reminder(id: reminder.id, title: "Đứng dậy", schedule: .activeUse(minutes: 45))])

            try store.update(ReminderCoreTests.interval(5, title: "unknown"))
            #expect(store.reminders.count == 1)

            #expect(throws: ReminderValidationError.intervalOutOfRange) {
                try store.update(Reminder(id: reminder.id, title: "x", schedule: .activeUse(minutes: 0)))
            }
            #expect(store.reminders.first?.schedule == .activeUse(minutes: 45))

            store.setEnabled(id: reminder.id, false)
            #expect(store.reminders.first?.enabled == false)
            store.remove(id: reminder.id)
            #expect(store.reminders.isEmpty)
        }

        @Test func settingsAreClampedWhenStored() {
            let store = ReminderStore(location: nil)
            var settings = ReminderSettings.default
            settings.breakMinutes = 0
            settings.catchUpMinutes = 999
            store.setSettings(settings)
            #expect(store.settings == ReminderSettings(breakMinutes: 1, catchUpMinutes: 240))
        }

        private func write(_ text: String, to dir: TempStoreDirectory) throws {
            try FileManager.default.createDirectory(at: dir.url, withIntermediateDirectories: true)
            try Data(text.utf8).write(to: dir.url.appending(path: ReminderStore.fileName))
        }
    }
}
