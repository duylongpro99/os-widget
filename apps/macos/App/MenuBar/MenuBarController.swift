import AppKit
import OSWidgetKit
import SwiftUI
import os

extension Notification.Name {
    /// Posted on the main queue to show the item list, for example from the popup's "+N" row.
    static let openItemListRequested = Notification.Name("local.oswidget.open-item-list")
}

/// Owns the menu bar icon. A left click toggles the item list in a popover; a right click (or
/// control-click) opens the status menu. The icon is Sẻ, which plays a short animation per state change
/// (see `MenuBarIconAnimator`).
@MainActor
final class MenuBarController: NSObject, NSPopoverDelegate {
    private let environment: AppEnvironment
    private let statusItem: NSStatusItem
    private let popover = NSPopover()
    private let listModel = ItemListModel()
    private lazy var settingsWindow = SettingsWindowController(env: environment)
    private lazy var detailWindow = DetailWindowController(env: environment)
    private let syncStatus = SyncWiring.status
    private lazy var statusMenu = StatusMenu(
        store: environment.store,
        status: { [syncStatus] in syncStatus.status },
        retryNow: { SyncWiring.retryNow() }
    ) { [weak self] in
        self?.settingsWindow.show()
    }
    private var announcementReader = AnnouncementReader()
    private var iconAnimator: MenuBarIconAnimator?
    private var openListObserver: NSObjectProtocol?
    private var resignActiveObserver: NSObjectProtocol?
    /// Watches clicks in other apps while the list shows; `nil` while it is closed.
    private var outsideClickMonitor: Any?
    private let log = Logger(subsystem: "local.oswidget.app", category: "menu")

    /// True while the item list is showing. The popup stays closed while it is.
    var isListOpen: Bool { popover.isShown }

    init(env: AppEnvironment) {
        environment = env
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        announcementReader = AnnouncementReader(after: env.store.announcement?.serial)

        popover.behavior = .transient
        popover.animates = false
        popover.delegate = self
        let hosting = NSHostingController(rootView: ItemListView(
            store: env.store,
            model: listModel,
            syncStatus: syncStatus,
            openSettings: { [weak self] in self?.openSettingsFromList() },
            openDetail: { [weak self] id in self?.openDetail(id) }
        ).environment(env.themeClock))
        hosting.sizingOptions = .preferredContentSize
        popover.contentViewController = hosting

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(handleClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            // Sẻ is drawn at its own size; scaling would shrink it back to the default icon size.
            button.imageScaling = .scaleNone
            iconAnimator = MenuBarIconAnimator(button: button)
        }
        openListObserver = NotificationCenter.default.addObserver(
            forName: .openItemListRequested, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.showList(focus: nil) }
        }
        resignActiveObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.closeList(.resignActive) }
        }
        observeStore()
        LaunchAtLogin.enableOnFirstLaunch()
    }

    /// The icon's frame in screen coordinates, or `nil` when the button is not on screen.
    func anchorRect() -> NSRect? {
        guard let button = statusItem.button, let window = button.window else { return nil }
        return window.convertToScreen(button.convert(button.bounds, to: nil))
    }

    // MARK: - Clicks

    @objc private func handleClick(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showMenu()
        } else if popover.isShown {
            closeList(.icon)
        } else {
            showList(focus: nil)
        }
    }

    private func showMenu() {
        closeList(.menu)
        statusItem.menu = statusMenu.menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    /// Shows the list, or keeps it open, and expands, scrolls to and flashes the item with this id when
    /// there is one. An id that is not listed opens the list without focus.
    func showList(focus id: String?) {
        guard let button = statusItem.button else { return }
        if !popover.isShown {
            presentList(from: button)
        }
        if let id {
            let store = environment.store
            let ids = store.visibleItems.map(\.id)
            if listModel.focus(id, in: ids).marksRead, store.item(id: id)?.isRead == false {
                store.markRead(id)
            }
        }
    }

    private func presentList(from button: NSStatusBarButton) {
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        log.info("list.shown active=\(NSApp.isActive, privacy: .public)")
        // A global monitor only sees events sent to other apps, so clicks in the list, the popup
        // and the settings window never reach it.
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let iconFrame = self.anchorRect()
                if ItemListDismissal.closesList(clickAt: NSEvent.mouseLocation, iconFrame: iconFrame) {
                    self.closeList(.outsideClick)
                }
            }
        }
    }

    /// Opens the larger window on an item and closes the list under the icon.
    private func openDetail(_ id: String) {
        if popover.isShown {
            log.info("list.closed reason=open_detail")
            popover.performClose(nil)
        }
        detailWindow.show(itemID: id)
    }

    private func closeList(_ reason: ItemListDismissal.Reason) {
        guard popover.isShown else { return }
        log.info("list.closed reason=\(reason.rawValue, privacy: .public)")
        popover.performClose(nil)
    }

    private func openSettingsFromList() {
        if popover.isShown {
            log.info("list.closed reason=open_settings")
            popover.performClose(nil)
        }
        settingsWindow.show()
    }

    func popoverDidClose(_ notification: Notification) {
        if let outsideClickMonitor {
            NSEvent.removeMonitor(outsideClickMonitor)
            self.outsideClickMonitor = nil
        }
        listModel.clear()
    }

    // MARK: - Store observation

    /// Re-renders the icon when the unread count or the sync status changes, and highlights items
    /// announced while the list is open. Observation fires once per registration, so each change
    /// registers again.
    private func observeStore() {
        let store = environment.store
        let syncStatus = syncStatus
        let (unread, _, status, quietMode) = withObservationTracking {
            (store.unreadCount, store.announcement, syncStatus.status, store.popupSettings.quietMode)
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeStore() }
        }
        // Every announcement since the last change, so two made in one turn are both highlighted.
        let announcement = announcementReader.next(from: store)
        updateIcon(unreadCount: unread, status: status, quietMode: quietMode, isAnnouncing: announcement != nil)
        if let announcement, popover.isShown {
            listModel.highlight(announcement.items.map(\.id))
        }
    }

    private func updateIcon(unreadCount: Int, status: SyncStatus?, quietMode: Bool, isAnnouncing: Bool) {
        guard let iconAnimator else { return }
        var description = ["What's up"]
        if status?.isWarning == true, let message = status?.message(now: Date()) {
            description.append(message)
        }
        if unreadCount > 0 {
            description.append("có mục chưa đọc")
        }
        iconAnimator.update(
            state: MenuBarIconState.resolve(
                unreadCount: unreadCount, status: status, quietMode: quietMode, isAnnouncing: isAnnouncing
            ),
            showsBadge: MenuBarIconState.showsBadge(unreadCount: unreadCount),
            accessibilityDescription: description.joined(separator: ", ")
        )
    }
}
