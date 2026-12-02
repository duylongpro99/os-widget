import Foundation

/// The lines the reminder runner writes to the log. They carry ids and numbers only, never a title or
/// text, and are built here so their shape can be tested.
public enum ReminderDiagnostics {
    /// What changed between two states of the reminder list and thresholds.
    public enum Change: Equatable, Sendable {
        case changed(id: Reminder.ID, enabled: Bool, kind: ReminderScheduler.Kind)
        case removed(id: Reminder.ID)
        case settings(breakMinutes: Int, catchUpMinutes: Int)
    }

    /// The reminders that were added or edited, then the ones removed, then the thresholds when they
    /// differ. A reminder that did not change gives nothing.
    public static func changes(
        from old: [Reminder], settings oldSettings: ReminderSettings,
        to new: [Reminder], settings newSettings: ReminderSettings
    ) -> [Change] {
        let oldByID = Dictionary(old.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let newIDs = Set(new.map(\.id))
        var result: [Change] = []
        for reminder in new where oldByID[reminder.id] != reminder {
            result.append(.changed(id: reminder.id, enabled: reminder.enabled, kind: kind(of: reminder)))
        }
        for reminder in old where !newIDs.contains(reminder.id) {
            result.append(.removed(id: reminder.id))
        }
        if oldSettings != newSettings {
            result.append(.settings(breakMinutes: newSettings.breakMinutes, catchUpMinutes: newSettings.catchUpMinutes))
        }
        return result
    }

    public static func line(for change: Change) -> String {
        switch change {
        case .changed(let id, let enabled, let kind):
            "reminder.changed id=\(idText(id)) enabled=\(enabled) kind=\(kind.rawValue)"
        case .removed(let id):
            "reminder.removed id=\(idText(id))"
        case .settings(let breakMinutes, let catchUpMinutes):
            "reminder.settings break_min=\(breakMinutes) catchup_min=\(catchUpMinutes)"
        }
    }

    /// `reasons` is the set after the pause was applied.
    public static func pauseLine(reason: String, reasons: [String], idleSeconds: TimeInterval) -> String {
        "reminder.pause reason=\(reason) reasons=\(list(reasons)) idle_s=\(Int(idleSeconds))"
    }

    /// `reasons` is the set after the resume was applied.
    public static func resumeLine(reason: String, reasons: [String], counting: Bool) -> String {
        "reminder.resume reason=\(reason) reasons=\(list(reasons)) counting=\(counting)"
    }

    public static func heartbeatLine(scheduler: ReminderScheduler) -> String {
        "reminder.heartbeat paused=\(scheduler.isPaused) reasons=\(list(scheduler.pauseReasonNames))"
            + " tracked=\(scheduler.activeUse.trackedCount) max_elapsed_s=\(Int(scheduler.activeUse.maxElapsed))"
    }

    /// Whether the scheduler is counting use: not paused and at least one interval reminder tracked.
    public static func isCounting(_ scheduler: ReminderScheduler) -> Bool {
        !scheduler.isPaused && scheduler.activeUse.trackedCount > 0
    }

    private static func kind(of reminder: Reminder) -> ReminderScheduler.Kind {
        if case .activeUse = reminder.schedule { .interval } else { .daily }
    }

    private static func idText(_ id: Reminder.ID) -> String { id.uuidString.lowercased() }

    private static func list(_ reasons: [String]) -> String { reasons.isEmpty ? "none" : reasons.joined(separator: ",") }
}
