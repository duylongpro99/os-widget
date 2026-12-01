import Foundation
import Testing
@testable import OSWidgetKit

@Suite("CountdownBarMotion")
struct CountdownBarMotionTests {
    private let start = TestData.now

    @Test func aFreshCountdownRunsFromFullForItsWholeDuration() {
        let countdown = PopupCountdown(startingAt: start)
        #expect(CountdownBarMotion(countdown, at: start) == .running(fromFraction: 1, duration: 30))
    }

    @Test func aRunningCountdownContinuesFromWhereItIs() {
        let countdown = PopupCountdown(startingAt: start)
        #expect(CountdownBarMotion(countdown, at: start.addingTimeInterval(20)) == .running(fromFraction: 1.0 / 3, duration: 10))
    }

    @Test func aPausedCountdownHoldsItsFraction() {
        var countdown = PopupCountdown(startingAt: start)
        countdown.pause(at: start.addingTimeInterval(20))
        #expect(CountdownBarMotion(countdown, at: start.addingTimeInterval(45)) == .held(fraction: 1.0 / 3))
    }

    @Test func aResumedCountdownRunsFromTheHeldFractionForTheTimeLeft() {
        var countdown = PopupCountdown(startingAt: start)
        countdown.pause(at: start.addingTimeInterval(20))
        let resumedAt = start.addingTimeInterval(45)
        countdown.resume(at: resumedAt)
        #expect(CountdownBarMotion(countdown, at: resumedAt) == .running(fromFraction: 1.0 / 3, duration: 10))
    }

    @Test func anExpiredCountdownHoldsAnEmptyBar() {
        let countdown = PopupCountdown(startingAt: start)
        #expect(CountdownBarMotion(countdown, at: start.addingTimeInterval(30)) == .held(fraction: 0))
        #expect(CountdownBarMotion(countdown, at: start.addingTimeInterval(99)) == .held(fraction: 0))
    }

    @Test func noCountdownHidesTheBar() {
        #expect(CountdownBarMotion(nil, at: start) == .hidden)
    }
}
