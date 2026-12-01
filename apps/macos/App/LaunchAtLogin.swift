import Foundation
import OSWidgetKit
import ServiceManagement
import os

/// Starts the app at login through `SMAppService.mainApp`. It is enabled on the first launch; after
/// that only the user's choice in the menu changes it, except that a moved or renamed bundle registers
/// again so Login Items shows its current name and path.
@MainActor
enum LaunchAtLogin {
    private static let configuredKey = "launchAtLoginConfigured"
    private static let pathKey = "launchAtLoginPath"
    private static let choiceKey = "launchAtLoginChoice"
    private static let log = Logger(subsystem: "local.oswidget.app", category: "login")

    static var status: SMAppService.Status {
        SMAppService.mainApp.status
    }

    static var isEnabled: Bool {
        status == .enabled
    }

    /// Registers the app on the first launch. Once registration succeeds or waits for the user's
    /// approval, later launches leave the user's choice alone; a failed registration is tried again on
    /// the next launch. When the bundle path differs from the one recorded at the last registration, the
    /// app unregisters and registers again, unless the user turned the login item off.
    static func enableOnFirstLaunch(defaults: UserDefaults = .standard) {
        let currentPath = Bundle.main.bundlePath
        let storedPath = defaults.string(forKey: pathKey)
        let userChoice = defaults.object(forKey: choiceKey) as? Bool
        switch LoginItemMigration.action(
            configured: defaults.bool(forKey: configuredKey), storedPath: storedPath,
            currentPath: currentPath, userChoice: userChoice)
        {
        case .none:
            if storedPath != currentPath { defaults.set(currentPath, forKey: pathKey) }
        case .registerFirstLaunch:
            if apply(true) || status == .requiresApproval {
                defaults.set(true, forKey: configuredKey)
                defaults.set(currentPath, forKey: pathKey)
            }
        case .reregister:
            try? SMAppService.mainApp.unregister()
            let registered = apply(true)
            let from = storedPath == nil ? "none" : "old"
            log.info("login.migrate from=\(from, privacy: .public) status=\(String(describing: status), privacy: .public)")
            if registered || status == .requiresApproval {
                defaults.set(currentPath, forKey: pathKey)
            }
        }
    }

    /// The user's choice from the menu: registers or unregisters the app and remembers the choice, so a
    /// later move of the bundle does not turn a login item back on that the user turned off.
    @discardableResult
    static func setEnabled(_ enabled: Bool, defaults: UserDefaults = .standard) -> Bool {
        defaults.set(enabled, forKey: choiceKey)
        defaults.set(Bundle.main.bundlePath, forKey: pathKey)
        return apply(enabled)
    }

    /// Registers or unregisters the app. Returns false when `SMAppService` reports an error.
    private static func apply(_ enabled: Bool) -> Bool {
        defer {
            if status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            }
        }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            log.info("login.set enabled=\(enabled, privacy: .public) status=\(String(describing: status), privacy: .public)")
            return true
        } catch {
            log.error("login.set_failed enabled=\(enabled, privacy: .public) error=\(String(describing: error), privacy: .public)")
            return false
        }
    }
}
