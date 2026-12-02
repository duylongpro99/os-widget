import CoreGraphics
import Foundation
import Testing
@testable import OSWidgetKit

@Suite("Lock fallback")
struct LockFallbackTests {
    /// Feeds `readings` of (only the lock pauses, lock state) in order and returns each decision.
    private func decisions(_ readings: [(Bool, Bool?)]) -> [Bool] {
        var fallback = LockFallback()
        return readings.map { fallback.check(onlyLockPauses: $0.0, screenLocked: $0.1) }
    }

    @Test func twoUnlockedReadingsWhileOnlyTheLockPausesResume() {
        // The count starts again after a resume.
        #expect(decisions([(true, false), (true, false), (true, false)]) == [false, true, false])
    }

    @Test func aLockedOrUnreadableReadingStartsTheCountAgain() {
        let readings: [(Bool, Bool?)] = [(true, false), (true, true), (true, false), (true, nil), (true, false), (true, false)]
        #expect(decisions(readings) == [false, false, false, false, false, true])
    }

    @Test func anotherPauseReasonNeverResumes() {
        #expect(decisions(Array(repeating: (false, false), count: 5)) == Array(repeating: false, count: 5))
        #expect(decisions([(true, false), (false, false), (true, false)]) == [false, false, false])
    }

    @Test func sessionFlagIsReadAsLockedNotLockedOrUnknown() {
        #expect(LockFallback.screenLocked(inSession: ["CGSSessionScreenIsLocked": NSNumber(value: true), kCGSessionOnConsoleKey as String: NSNumber(value: true)]) == true)
        #expect(LockFallback.screenLocked(inSession: ["CGSSessionScreenIsLocked": NSNumber(value: false)]) == false)
        #expect(LockFallback.screenLocked(inSession: [kCGSessionOnConsoleKey as String: NSNumber(value: true)]) == false)
        #expect(LockFallback.screenLocked(inSession: [kCGSessionOnConsoleKey as String: NSNumber(value: false)]) == true)
        #expect(LockFallback.screenLocked(inSession: [:]) == false)
        #expect(LockFallback.screenLocked(inSession: nil) == nil)
    }

    @Test func schedulerReportsWhenTheLockIsTheOnlyPause() {
        var scheduler = ReminderSchedulerTests.scheduler([ReminderSchedulerTests.interval(20)], at: ReminderSchedulerTests.date(9))
        #expect(!scheduler.isPausedOnlyByLock)
        _ = scheduler.pause(.screenLocked, now: ReminderSchedulerTests.date(9), uptime: .distantPast, idleSeconds: 0)
        #expect(scheduler.isPausedOnlyByLock)
        _ = scheduler.pause(.displayAsleep, now: ReminderSchedulerTests.date(9), uptime: .distantPast, idleSeconds: 0)
        #expect(!scheduler.isPausedOnlyByLock)
        _ = scheduler.resume(.displayAsleep, now: ReminderSchedulerTests.date(9), uptime: .distantPast)
        #expect(scheduler.isPausedOnlyByLock)
        _ = scheduler.resume(.screenLocked, now: ReminderSchedulerTests.date(9), uptime: .distantPast)
        #expect(!scheduler.isPausedOnlyByLock)
    }
}
