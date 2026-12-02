import Foundation
import Observation
import os

private let log = Logger(subsystem: "local.oswidget.app", category: "reminder")

/// The reminders the user defined and their shared thresholds, observed by the Settings form and the
/// scheduler.
///
/// Persisted to `reminders.json` next to `store.json` after every change; the app is the only writer.
/// Reading is lenient: one malformed reminder is dropped instead of losing the file, and a missing
/// `settings` key gives the defaults.
@MainActor
@Observable
public final class ReminderStore {
    public nonisolated static let fileName = ReminderFile.fileName

    /// In the order the user added them.
    public private(set) var reminders: [Reminder] = []
    public private(set) var settings: ReminderSettings = .default

    @ObservationIgnored private let fileURL: URL?

    /// Creates a store backed by `reminders.json` in `location`, loading it when present. With a `nil`
    /// location the store keeps everything in memory only.
    public init(location: StoreLocation?) {
        guard let location else {
            fileURL = nil
            return
        }
        do {
            fileURL = try location.directory().appending(path: ReminderFile.fileName)
        } catch {
            log.error("reminder.directory_failed error=\(String(describing: error), privacy: .public)")
            fileURL = nil
            return
        }
        load()
    }

    /// The store the running app uses, in the App Group container, or in memory when that is unavailable.
    public static func live() -> ReminderStore {
        do {
            return ReminderStore(location: try StoreLocation.appGroup())
        } catch {
            log.error("reminder.location_unavailable error=\(String(describing: error), privacy: .public)")
            return ReminderStore(location: nil)
        }
    }

    public func reminder(id: Reminder.ID) -> Reminder? {
        reminders.first { $0.id == id }
    }

    // MARK: - Editing

    /// Appends `reminder` with its title trimmed, or replaces the stored one with the same id.
    public func add(_ reminder: Reminder) throws(ReminderValidationError) {
        let valid = try reminder.validated().get()
        if let index = reminders.firstIndex(where: { $0.id == valid.id }) {
            reminders[index] = valid
        } else {
            reminders.append(valid)
        }
        save()
    }

    /// Replaces the stored reminder with the same id. An unknown id changes nothing.
    public func update(_ reminder: Reminder) throws(ReminderValidationError) {
        let valid = try reminder.validated().get()
        guard let index = reminders.firstIndex(where: { $0.id == valid.id }) else { return }
        guard reminders[index] != valid else { return }
        reminders[index] = valid
        save()
    }

    public func remove(id: Reminder.ID) {
        guard let index = reminders.firstIndex(where: { $0.id == id }) else { return }
        reminders.remove(at: index)
        save()
    }

    public func setEnabled(id: Reminder.ID, _ enabled: Bool) {
        guard let index = reminders.firstIndex(where: { $0.id == id }), reminders[index].enabled != enabled else { return }
        reminders[index].enabled = enabled
        save()
    }

    /// Stores new thresholds; values outside their ranges are clamped by `ReminderSettings`.
    public func setSettings(_ settings: ReminderSettings) {
        let clamped = ReminderSettings(breakMinutes: settings.breakMinutes, catchUpMinutes: settings.catchUpMinutes)
        guard clamped != self.settings else { return }
        self.settings = clamped
        save()
    }

    // MARK: - Persistence

    private func load() {
        guard let fileURL else { return }
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch CocoaError.fileReadNoSuchFile {
            return
        } catch {
            log.error("reminder.read_failed error=\(String(describing: error), privacy: .public)")
            return
        }
        do {
            let file = try ReminderFile.decode(data)
            reminders = file.reminders
            settings = file.settings
        } catch {
            log.error("reminder.file_corrupt starting_empty=true")
        }
    }

    private func save() {
        guard let fileURL else { return }
        do {
            let data = try ReminderFile(settings: settings, reminders: reminders).encoded()
            try data.write(to: fileURL, options: .atomic)
        } catch {
            log.error("reminder.write_failed error=\(String(describing: error), privacy: .public)")
        }
    }
}

/// The on-disk form of `reminders.json`. The keys and `version` are a contract with every installed
/// build of the app, so they never change without a new version number.
struct ReminderFile: Codable {
    static let fileName = "reminders.json"

    var version = 1
    var settings: ReminderSettings
    var reminders: [Reminder]

    enum CodingKeys: String, CodingKey {
        case version, settings, reminders
    }

    init(settings: ReminderSettings, reminders: [Reminder]) {
        self.settings = settings
        self.reminders = reminders
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decode(Int.self, forKey: .version)
        settings = try c.decodeIfPresent(ReminderSettings.self, forKey: .settings) ?? .default
        reminders = try c.decodeIfPresent(LossyArray<Reminder>.self, forKey: .reminders)?.elements ?? []
    }

    static func decode(_ data: Data) throws -> ReminderFile {
        try ServerJSON.makeDecoder().decode(ReminderFile.self, from: data)
    }

    func encoded() throws -> Data {
        try ServerJSON.makeEncoder().encode(self)
    }
}
