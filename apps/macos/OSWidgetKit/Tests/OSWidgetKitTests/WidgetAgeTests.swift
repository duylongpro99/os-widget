import Foundation
import OSWidgetKit
import Testing

/// The age the widgets show next to an item: one unit, no sign, no "ago".
struct WidgetAgeTests {
    private let now = TestData.now
    private let vietnamese = Locale(identifier: "vi_VN")

    private func age(secondsAgo: TimeInterval) -> String {
        String(WidgetAge.format(since: now.addingTimeInterval(-secondsAgo)).locale(vietnamese).format(now).characters)
    }

    @Test func showsOneUnitWithoutSign() {
        #expect(age(secondsAgo: 43 * 60 + 7) == "43 phút")
        #expect(age(secondsAgo: 2 * 60) == "2 phút")
        #expect(age(secondsAgo: 3 * 3600 + 25 * 60) == "3 giờ")
        #expect(age(secondsAgo: 2 * 86400 + 3600) == "2 ngày")
    }

    @Test func underAMinuteShowsSeconds() {
        #expect(age(secondsAgo: 30) == "30 giây")
    }
}
