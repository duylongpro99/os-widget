import Foundation

/// When a time-of-day reminder fires, in the calendar's time zone.
///
/// A time skipped by a daylight-saving change fires at the first moment after the gap; a time that
/// occurs twice fires at its first occurrence.
public enum DailySchedule {
    /// The first fire strictly after `date`, or `nil` for an interval schedule or one with no weekdays.
    public static func nextFire(after date: Date, schedule: Schedule, calendar: Calendar = .current) -> Date? {
        guard case .daily(let hour, let minute, let weekdays) = schedule else { return nil }
        return weekdays
            .compactMap { weekday in
                calendar.nextDate(
                    after: date,
                    matching: DateComponents(hour: hour, minute: minute, second: 0, weekday: weekday),
                    matchingPolicy: .nextTime,
                    repeatedTimePolicy: .first,
                    direction: .forward
                )
            }
            .min()
    }

    /// The most recent fire in `(lastCheck, now]` that is at most `graceSeconds` old at `now`, or `nil`.
    /// Used on wake to catch up one fire missed while asleep; a grace of 0 or less never catches up.
    public static func missedFire(
        lastCheck: Date,
        now: Date,
        schedule: Schedule,
        graceSeconds: TimeInterval,
        calendar: Calendar = .current
    ) -> Date? {
        guard graceSeconds > 0, lastCheck < now else { return nil }
        let earliest = now.addingTimeInterval(-graceSeconds)
        var cursor = max(lastCheck, earliest.addingTimeInterval(-1))
        var latest: Date?
        while let fire = nextFire(after: cursor, schedule: schedule, calendar: calendar), fire <= now {
            if fire > lastCheck, fire >= earliest { latest = fire }
            cursor = fire
        }
        return latest
    }
}
