import Foundation
import Testing
@testable import OSWidgetKit

@Suite("Request budget")
struct RequestBudgetTests {
    static let start = TestData.now

    @Test func twentyFiveRequestsAtOnceSendTwentyAndTheTwentyFirstGoesSixSecondsLater() {
        var budget = RequestBudget()
        let waits = (0..<25).map { _ in budget.take(now: Self.start) }
        #expect(waits.prefix(20).allSatisfy { $0 == nil })
        #expect(waits.suffix(5).allSatisfy { $0 == 6 })

        #expect(budget.take(now: Self.start.addingTimeInterval(5)) == 1)
        #expect(budget.take(now: Self.start.addingTimeInterval(6)) == nil)
        #expect(budget.take(now: Self.start.addingTimeInterval(6)) == 6)
    }

    @Test func tenRequestsAMinuteOnceTheBurstIsSpent() {
        var budget = RequestBudget()
        for _ in 0..<20 {
            _ = budget.take(now: Self.start)
        }
        var sent = 0
        for second in 1...60 {
            while budget.take(now: Self.start.addingTimeInterval(TimeInterval(second))) == nil {
                sent += 1
            }
        }
        #expect(sent == 10)
    }

    @Test func theBucketRefillsNoFurtherThanItsCapacity() {
        var budget = RequestBudget()
        _ = budget.take(now: Self.start)
        let later = Self.start.addingTimeInterval(24 * 60 * 60)
        let sent = (0..<30).count { _ in budget.take(now: later) == nil }
        #expect(sent == 20)
    }

    @Test func aClockGoingBackDoesNotAddTokens() {
        var budget = RequestBudget(capacity: 1, refillInterval: 6)
        #expect(budget.take(now: Self.start) == nil)
        #expect(budget.take(now: Self.start.addingTimeInterval(-60)) != nil)
        #expect(budget.take(now: Self.start.addingTimeInterval(6)) == nil)
    }
}
