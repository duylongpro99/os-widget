import Foundation

/// What decides whether an item may open the popup: the popup switch of its server kind, or the one
/// switch of the reminders made on this Mac. The two live apart, so no server kind name, `reminder`
/// included, can share the local reminders' switch.
public enum PopupKey: Hashable, Sendable {
    case kind(String)
    case localReminders
}

/// Which items may open the popup by themselves. Every kind and local reminders are enabled and quiet mode
/// is off by default. Quiet mode is a manual switch: it stays on, across restarts, until the user turns it
/// off.
public struct PopupSettings: Codable, Sendable, Hashable {
    /// Server kinds whose popup is off.
    public var disabledKinds: Set<String>
    /// Whether local reminders open the popup.
    public var remindersEnabled: Bool
    public var quietMode: Bool

    /// The name local reminders' switch had in `disabled_kinds` before it got its own field.
    static let legacyReminderKind = "reminder"

    public init(disabledKinds: Set<String> = [], remindersEnabled: Bool = true, quietMode: Bool = false) {
        self.disabledKinds = disabledKinds
        self.remindersEnabled = remindersEnabled
        self.quietMode = quietMode
    }

    public static let `default` = PopupSettings()

    /// Whether items of the server kind `kind` may open the popup.
    public func isEnabled(kind: String) -> Bool {
        !disabledKinds.contains(kind)
    }

    public func isEnabled(_ key: PopupKey) -> Bool {
        switch key {
        case .kind(let kind): isEnabled(kind: kind)
        case .localReminders: remindersEnabled
        }
    }

    public mutating func setKind(_ kind: String, enabled: Bool) {
        if enabled {
            disabledKinds.remove(kind)
        } else {
            disabledKinds.insert(kind)
        }
    }

    public mutating func set(_ key: PopupKey, enabled: Bool) {
        switch key {
        case .kind(let kind): setKind(kind, enabled: enabled)
        case .localReminders: remindersEnabled = enabled
        }
    }

    enum CodingKeys: String, CodingKey {
        case disabledKinds = "disabled_kinds"
        case remindersEnabled = "reminders_enabled"
        case quietMode = "quiet_mode"
    }

    /// A file written before `reminders_enabled` existed kept the reminders' switch as `reminder` in
    /// `disabled_kinds`. No server kind had that name then (the server accepts only `notification`,
    /// `vocab` and `generic`), so it moves to `remindersEnabled` and leaves the kinds. Once the field is
    /// present, `reminder` in `disabled_kinds` is a server kind like any other.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        var kinds = try c.decodeIfPresent(Set<String>.self, forKey: .disabledKinds) ?? []
        if let enabled = try c.decodeIfPresent(Bool.self, forKey: .remindersEnabled) {
            remindersEnabled = enabled
        } else {
            remindersEnabled = kinds.remove(Self.legacyReminderKind) == nil
        }
        disabledKinds = kinds
        quietMode = try c.decodeIfPresent(Bool.self, forKey: .quietMode) ?? false
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(disabledKinds.sorted(), forKey: .disabledKinds)
        try c.encode(remindersEnabled, forKey: .remindersEnabled)
        try c.encode(quietMode, forKey: .quietMode)
    }
}
