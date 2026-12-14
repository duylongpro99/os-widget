import AppKit
import OSWidgetKit

/// The right-click menu of the menu bar icon: the sync status when it is not ok (with the time of the next
/// try and a button to try again now while the client holds back, and a button to the settings when the
/// token is refused), popup switches per kind (local reminders have their own, "Nhắc nhở"), quiet mode,
/// launch at login, the web sign-in code while this Mac is linked, settings and quit. It is rebuilt every time it opens, so it always shows the current state.
@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    /// Popup keys always listed, even before any item with that key arrives.
    static let knownKinds: [PopupKey] = [.kind("notification"), .kind("generic"), .kind("vocab"), .localReminders]

    let menu = NSMenu()
    private let store: ItemStore
    private let status: () -> SyncStatus?
    private let retryNow: () -> Void
    private let openSettings: () -> Void

    init(store: ItemStore, status: @escaping () -> SyncStatus?, retryNow: @escaping () -> Void, openSettings: @escaping () -> Void) {
        self.store = store
        self.status = status
        self.retryNow = retryNow
        self.openSettings = openSettings
        super.init()
        menu.delegate = self
        menu.autoenablesItems = false
    }

    /// The known popup keys, then every other popup key of a stored item that is not deleted, sorted.
    static func kinds(in items: [Item]) -> [PopupKey] {
        let others = Set(items.filter { !$0.isDeleted }.map(\.popupKey)).subtracting(knownKinds)
        return knownKinds + others.sorted { title(ofPopupKey: $0) < title(ofPopupKey: $1) }
    }

    /// The menu title of a popup key: "Nhắc nhở" for local reminders, the kind name otherwise.
    static func title(ofPopupKey key: PopupKey) -> String {
        switch key {
        case .kind(let kind): kind
        case .localReminders: "Nhắc nhở"
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let settings = store.popupSettings

        if let status = status(), let message = status.message(now: Date()) {
            let line = NSMenuItem(title: message, action: nil, keyEquivalent: "")
            line.isEnabled = false
            if status.isWarning {
                line.image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: nil)
            }
            menu.addItem(line)
            if status.offersRetry {
                menu.addItem(item("Thử lại ngay", #selector(retrySync)))
            }
            if status.needsSettings {
                menu.addItem(item("Mở Cài đặt…", #selector(showSettings)))
            }
            menu.addItem(.separator())
        }

        menu.addItem(.sectionHeader(title: "Popup tự mở"))
        for kind in Self.kinds(in: store.items) {
            let entry = item(Self.title(ofPopupKey: kind), #selector(togglePopupKind(_:)))
            entry.representedObject = kind
            entry.state = settings.isEnabled(kind) ? .on : .off
            entry.indentationLevel = 1
            menu.addItem(entry)
        }
        let quiet = item("Chế độ yên lặng", #selector(toggleQuietMode))
        quiet.state = settings.quietMode ? .on : .off
        menu.addItem(quiet)

        menu.addItem(.separator())
        let login = item("Mở khi đăng nhập", #selector(toggleLaunchAtLogin))
        switch LaunchAtLogin.status {
        case .enabled: login.state = .on
        case .requiresApproval: login.state = .mixed
        default: login.state = .off
        }
        menu.addItem(login)
        if store.account != nil {
            menu.addItem(item("Mã đăng nhập web…", #selector(showLoginCode)))
        }
        menu.addItem(item("Cài đặt…", #selector(showSettings), key: ","))
        menu.addItem(.separator())
        menu.addItem(item("Thoát What's up", #selector(quit), key: "q"))
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func togglePopupKind(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? PopupKey else { return }
        store.setPopup(key, enabled: !store.popupSettings.isEnabled(key))
    }

    @objc private func toggleQuietMode() {
        store.setQuietMode(!store.popupSettings.quietMode)
    }

    @objc private func toggleLaunchAtLogin() {
        LaunchAtLogin.setEnabled(LaunchAtLogin.status != .enabled)
    }

    @objc private func retrySync() {
        retryNow()
    }

    @objc private func showLoginCode() {
        LoginCodeWindowController.shared.show()
    }

    @objc private func showSettings() {
        openSettings()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
