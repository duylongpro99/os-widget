import Foundation

/// The short text the Settings list shows for a schedule, such as "Mỗi 20 phút dùng máy" or
/// "14:00 · T2–T6".
extension Schedule {
    /// Weekdays in the order a Vietnamese week is shown: Monday (2) first, Sunday (1) last.
    public static let displayWeekdays = [2, 3, 4, 5, 6, 7, 1]

    /// "T2" … "T7" for Monday to Saturday and "CN" for Sunday (`Calendar` numbering).
    public static func weekdayLabel(_ weekday: Int) -> String {
        weekday == 1 ? "CN" : "T\(weekday)"
    }

    public var summary: String {
        switch self {
        case .activeUse(let minutes):
            return "Mỗi \(minutes) phút dùng máy"
        case .daily(let hour, let minute, let weekdays):
            let time = String(format: "%02d:%02d", hour, minute)
            return "\(time) · \(Self.weekdaysText(weekdays))"
        }
    }

    /// Every day is "Hằng ngày"; three or more days in a row in display order become a range "T2–T6";
    /// other days are listed, "T7, CN".
    static func weekdaysText(_ weekdays: Set<Int>) -> String {
        let days = displayWeekdays.filter(weekdays.contains)
        if days.count == displayWeekdays.count { return "Hằng ngày" }
        var runs: [[Int]] = []
        for day in days {
            let position = displayWeekdays.firstIndex(of: day)!
            if let previous = runs.last?.last, displayWeekdays.firstIndex(of: previous)! == position - 1 {
                runs[runs.count - 1].append(day)
            } else {
                runs.append([day])
            }
        }
        return runs.flatMap { run -> [String] in
            if run.count >= 3 { return ["\(weekdayLabel(run.first!))–\(weekdayLabel(run.last!))"] }
            return run.map(weekdayLabel)
        }.joined(separator: ", ")
    }
}
