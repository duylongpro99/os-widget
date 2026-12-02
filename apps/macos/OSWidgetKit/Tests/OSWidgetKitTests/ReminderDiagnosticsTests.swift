import Foundation
import Testing
@testable import OSWidgetKit

@Suite("Reminder diagnostics")
struct ReminderDiagnosticsTests {
    static let settings = ReminderSettings(breakMinutes: 5, catchUpMinutes: 60)
    static let start = Date(timeIntervalSinceReferenceDate: 1_000)

    @Test func unchangedRemindersGiveNoChange() {
        let reminder = ReminderSchedulerTests.interval(20)
        #expect(ReminderDiagnostics.changes(from: [reminder], settings: Self.settings, to: [reminder], settings: Self.settings).isEmpty)
    }

    @Test func addedEditedAndToggledRemindersAreReportedOnce() {
        let kept = ReminderSchedulerTests.interval(20)
        let toggled = ReminderSchedulerTests.daily(9)
        let added = ReminderSchedulerTests.interval(5)
        var disabled = toggled
        disabled.enabled = false
        let changes = ReminderDiagnostics.changes(
            from: [kept, toggled], settings: Self.settings,
            to: [kept, disabled, added], settings: Self.settings
        )
        #expect(changes == [
            .changed(id: toggled.id, enabled: false, kind: .daily),
            .changed(id: added.id, enabled: true, kind: .interval),
        ])
    }

    @Test func editedTitleIsReportedWithoutTheTitle() {
        let reminder = ReminderSchedulerTests.interval(20, title: "Bí mật")
        var edited = reminder
        edited.title = "Khác"
        let changes = ReminderDiagnostics.changes(from: [reminder], settings: Self.settings, to: [edited], settings: Self.settings)
        #expect(changes.map(ReminderDiagnostics.line(for:)) == ["reminder.changed id=\(reminder.id.uuidString.lowercased()) enabled=true kind=interval"])
    }

    @Test func removedReminderAndChangedThresholdsAreReported() {
        let reminder = ReminderSchedulerTests.daily(9)
        let changes = ReminderDiagnostics.changes(
            from: [reminder], settings: Self.settings,
            to: [], settings: ReminderSettings(breakMinutes: 10, catchUpMinutes: 0)
        )
        #expect(changes.map(ReminderDiagnostics.line(for:)) == [
            "reminder.removed id=\(reminder.id.uuidString.lowercased())",
            "reminder.settings break_min=10 catchup_min=0",
        ])
    }

    @Test func pauseAndResumeLinesNameTheReasonsAfterTheCall() {
        #expect(ReminderDiagnostics.pauseLine(reason: "screenLocked", reasons: ["displayAsleep", "screenLocked"], idleSeconds: 12.9)
            == "reminder.pause reason=screenLocked reasons=displayAsleep,screenLocked idle_s=12")
        #expect(ReminderDiagnostics.resumeLine(reason: "screenLocked", reasons: [], counting: true)
            == "reminder.resume reason=screenLocked reasons=none counting=true")
    }

    @Test func heartbeatReportsPauseStateAndCounts() {
        var scheduler = ReminderSchedulerTests.scheduler([ReminderSchedulerTests.interval(20)], at: ReminderSchedulerTests.date(9))
        _ = scheduler.tick(now: ReminderSchedulerTests.date(9), uptime: Self.start, idleSeconds: 0)
        _ = scheduler.tick(now: ReminderSchedulerTests.date(9), uptime: Self.start.addingTimeInterval(30), idleSeconds: 0)
        #expect(ReminderDiagnostics.heartbeatLine(scheduler: scheduler) == "reminder.heartbeat paused=false reasons=none tracked=1 max_elapsed_s=30")
        #expect(ReminderDiagnostics.isCounting(scheduler))
        _ = scheduler.pause(.screenLocked, now: ReminderSchedulerTests.date(9), uptime: Self.start.addingTimeInterval(30), idleSeconds: 0)
        _ = scheduler.pause(.displayAsleep, now: ReminderSchedulerTests.date(9), uptime: Self.start.addingTimeInterval(30), idleSeconds: 0)
        #expect(ReminderDiagnostics.heartbeatLine(scheduler: scheduler) == "reminder.heartbeat paused=true reasons=displayAsleep,screenLocked tracked=1 max_elapsed_s=30")
        #expect(!ReminderDiagnostics.isCounting(scheduler))
    }

    @Test func heartbeatReportsTheLargestCountAmongSeveralReminders() {
        let counting = ReminderSchedulerTests.interval(20)
        var scheduler = ReminderSchedulerTests.scheduler([counting], at: ReminderSchedulerTests.date(9))
        _ = scheduler.tick(now: ReminderSchedulerTests.date(9), uptime: Self.start, idleSeconds: 0)
        _ = scheduler.tick(now: ReminderSchedulerTests.date(9), uptime: Self.start.addingTimeInterval(30), idleSeconds: 0)
        // A reminder added now starts at zero, below the one already counting.
        _ = scheduler.update(reminders: [counting, ReminderSchedulerTests.interval(5)], settings: Self.settings, now: ReminderSchedulerTests.date(9), uptime: Self.start.addingTimeInterval(30))
        #expect(ReminderDiagnostics.heartbeatLine(scheduler: scheduler) == "reminder.heartbeat paused=false reasons=none tracked=2 max_elapsed_s=30")
    }

    @Test func nothingIsCountedWithoutAnIntervalReminder() {
        let scheduler = ReminderSchedulerTests.scheduler([ReminderSchedulerTests.daily(9)], at: ReminderSchedulerTests.date(9))
        #expect(!ReminderDiagnostics.isCounting(scheduler))
        #expect(ReminderDiagnostics.heartbeatLine(scheduler: scheduler) == "reminder.heartbeat paused=false reasons=none tracked=0 max_elapsed_s=0")
    }
}
