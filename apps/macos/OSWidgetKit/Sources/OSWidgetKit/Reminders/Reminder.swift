import Foundation

/// A reminder the user defined on this Mac. It fires only here and is never sent to the server.
///
/// Values decoded from `reminders.json` are validated, so a stored reminder always has a one-line,
/// non-empty title and a schedule within range. Build new ones with `validated(...)`.
public struct Reminder: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    /// One line, never empty.
    public var title: String
    /// Markdown body; may be empty.
    public var text: String
    public var enabled: Bool
    public var schedule: Schedule

    /// Creates a reminder without checking it. `ReminderStore` rejects one that `validationError` flags.
    public init(id: UUID = UUID(), title: String, text: String = "", enabled: Bool = true, schedule: Schedule) {
        self.id = id
        self.title = title
        self.text = text
        self.enabled = enabled
        self.schedule = schedule
    }

    /// Returns the reminder with its title trimmed, or the first problem a form should show.
    public static func validated(
        id: UUID = UUID(),
        title: String,
        text: String = "",
        enabled: Bool = true,
        schedule: Schedule
    ) -> Result<Reminder, ReminderValidationError> {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return .failure(.emptyTitle) }
        if trimmed.contains(where: \.isNewline) { return .failure(.multilineTitle) }
        if let error = schedule.validationError { return .failure(error) }
        return .success(Reminder(id: id, title: trimmed, text: text, enabled: enabled, schedule: schedule))
    }

    /// This reminder checked and with its title trimmed.
    public func validated() -> Result<Reminder, ReminderValidationError> {
        Self.validated(id: id, title: title, text: text, enabled: enabled, schedule: schedule)
    }

    /// The first problem with this reminder, or `nil` when it can be stored.
    public var validationError: ReminderValidationError? {
        if case .failure(let error) = validated() { return error }
        return nil
    }

    enum CodingKeys: String, CodingKey {
        case id, title, text, enabled, schedule
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let decoded = Reminder(
            id: try c.decode(UUID.self, forKey: .id),
            title: try c.decode(String.self, forKey: .title),
            text: try c.decodeIfPresent(String.self, forKey: .text) ?? "",
            enabled: try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true,
            schedule: try c.decode(Schedule.self, forKey: .schedule)
        )
        switch decoded.validated() {
        case .success(let reminder):
            self = reminder
        case .failure(let error):
            throw DecodingError.dataCorrupted(.init(codingPath: c.codingPath, debugDescription: "Invalid reminder: \(error)"))
        }
    }
}

/// When a reminder fires.
///
/// Encoded as an object with a `type` key (`active_use` or `daily`) so new kinds can be added; an entry
/// of a kind this build does not know is dropped when `reminders.json` is read.
public enum Schedule: Codable, Hashable, Sendable {
    /// After every `minutes` of active use of this Mac.
    case activeUse(minutes: Int)
    /// At `hour:minute` local time on each of `weekdays` (`Calendar` numbering: 1 is Sunday, 7 Saturday).
    case daily(hour: Int, minute: Int, weekdays: Set<Int>)

    public static let activeUseMinutes = 1...480
    public static let hours = 0...23
    public static let minutes = 0...59
    public static let weekdayRange = 1...7

    /// The first problem with this schedule, or `nil`.
    public var validationError: ReminderValidationError? {
        switch self {
        case .activeUse(let minutes):
            return Self.activeUseMinutes.contains(minutes) ? nil : .intervalOutOfRange
        case .daily(let hour, let minute, let weekdays):
            if !Self.hours.contains(hour) || !Self.minutes.contains(minute) { return .timeOutOfRange }
            if weekdays.isEmpty { return .noWeekdays }
            if !weekdays.allSatisfy(Self.weekdayRange.contains) { return .weekdayOutOfRange }
            return nil
        }
    }

    enum CodingKeys: String, CodingKey {
        case type, minutes, hour, minute, weekdays
    }

    private enum Kind: String, Codable {
        case activeUse = "active_use"
        case daily
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        switch try c.decode(Kind.self, forKey: .type) {
        case .activeUse:
            self = .activeUse(minutes: try c.decode(Int.self, forKey: .minutes))
        case .daily:
            self = .daily(
                hour: try c.decode(Int.self, forKey: .hour),
                minute: try c.decode(Int.self, forKey: .minute),
                weekdays: Set(try c.decode([Int].self, forKey: .weekdays))
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .activeUse(let minutes):
            try c.encode(Kind.activeUse, forKey: .type)
            try c.encode(minutes, forKey: .minutes)
        case .daily(let hour, let minute, let weekdays):
            try c.encode(Kind.daily, forKey: .type)
            try c.encode(hour, forKey: .hour)
            try c.encode(minute, forKey: .minute)
            try c.encode(weekdays.sorted(), forKey: .weekdays)
        }
    }
}

/// Why a reminder cannot be stored. `message` is the text the Settings form shows.
public enum ReminderValidationError: Error, Equatable, Sendable {
    case emptyTitle
    case multilineTitle
    case intervalOutOfRange
    case timeOutOfRange
    case noWeekdays
    case weekdayOutOfRange

    public var message: String {
        switch self {
        case .emptyTitle: "Tiêu đề không được để trống."
        case .multilineTitle: "Tiêu đề chỉ được có một dòng."
        case .intervalOutOfRange:
            "Khoảng nhắc phải từ \(Schedule.activeUseMinutes.lowerBound) đến \(Schedule.activeUseMinutes.upperBound) phút."
        case .timeOutOfRange: "Giờ nhắc không hợp lệ."
        case .noWeekdays: "Chọn ít nhất một ngày trong tuần."
        case .weekdayOutOfRange: "Ngày trong tuần không hợp lệ."
        }
    }
}

/// Thresholds shared by every reminder, edited on the Settings "Nhắc nhở" tab.
public struct ReminderSettings: Codable, Hashable, Sendable {
    public static let breakMinutesRange = 1...60
    public static let catchUpMinutesRange = 0...240
    public static let `default` = ReminderSettings(breakMinutes: 5, catchUpMinutes: 60)

    /// A stretch with no input, with the screen locked or the Mac asleep at least this long resets the
    /// active-use count of every interval reminder.
    public var breakMinutes: Int
    /// A time-of-day fire missed while the Mac was asleep is caught up once on wake when no older than
    /// this; 0 turns catch-up off.
    public var catchUpMinutes: Int

    /// Values outside their ranges are clamped into them.
    public init(breakMinutes: Int, catchUpMinutes: Int) {
        self.breakMinutes = breakMinutes.clamped(to: Self.breakMinutesRange)
        self.catchUpMinutes = catchUpMinutes.clamped(to: Self.catchUpMinutesRange)
    }

    public var breakSeconds: TimeInterval { TimeInterval(breakMinutes * 60) }
    public var catchUpSeconds: TimeInterval { TimeInterval(catchUpMinutes * 60) }

    enum CodingKeys: String, CodingKey {
        case breakMinutes = "break_minutes"
        case catchUpMinutes = "catch_up_minutes"
    }

    /// A missing key takes its default.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            breakMinutes: try c.decodeIfPresent(Int.self, forKey: .breakMinutes) ?? Self.default.breakMinutes,
            catchUpMinutes: try c.decodeIfPresent(Int.self, forKey: .catchUpMinutes) ?? Self.default.catchUpMinutes
        )
    }
}

private extension Int {
    func clamped(to range: ClosedRange<Int>) -> Int {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}
