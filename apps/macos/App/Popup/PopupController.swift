import AppKit
import Observation
import OSWidgetKit
import SwiftUI
import os

/// Shows new items in a non-activating panel under the menu bar icon.
///
/// It watches `store.announcement` only, and reads every announcement not seen yet through an
/// `AnnouncementReader`, so several made in one turn arrive as one batch. Each batch goes through `PopupPolicy`; a shown
/// popup closes after 30 seconds without the pointer inside it, when the list opens, or when the user
/// clicks it. Closing without clicking the card leaves the item unread. `anchor` returns the icon's
/// frame on screen and `isListOpen` whether the item list is showing; both come from
/// `MenuBarController`.
@MainActor
final class PopupController {
    private let environment: AppEnvironment
    private let anchor: () -> NSRect?
    private let isListOpen: () -> Bool
    private let log = Logger(subsystem: "local.oswidget.app", category: "popup")

    private lazy var panel: PopupPanel = {
        let panel = PopupPanel { [weak self] inside in self?.pointerInside(inside) }
        panel.onCloseRequest = { [weak self] in self?.close(reason: "button") }
        return panel
    }()
    /// What the panel shows, or `nil` when it is closed.
    private var showing: PopupDecision?
    private var countdown: PopupCountdown? {
        didSet { countdownModel.countdown = countdown }
    }
    /// What the countdown bar draws.
    private let countdownModel = PopupCountdownModel()
    /// The opener the popup shows now, and the one it showed last so the next one differs.
    private var opener = Greeting.openers[0]
    private var lastOpener: String?
    private var closeTimer: Timer?
    /// Whether the pointer is inside the panel, from its tracking area.
    private var pointerIsInside = false
    private var reader = AnnouncementReader()
    private var popoverObserver: NSObjectProtocol?

    init(env: AppEnvironment, anchor: @escaping () -> NSRect?, isListOpen: @escaping () -> Bool) {
        environment = env
        self.anchor = anchor
        self.isListOpen = isListOpen
        // The only popover in the app is the item list, so a popover about to show means the list is opening.
        popoverObserver = NotificationCenter.default.addObserver(
            forName: NSPopover.willShowNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.close(reason: "list") }
        }
        observeAnnouncements()
        observeItems()
        #if DEBUG
        scheduleDebugAnnouncement()
        #endif
    }

    // MARK: - Announcements

    /// Observation reports one change for any number of announcements made before the `Task` runs, so
    /// the reader collects every one since the last batch handled.
    private func observeAnnouncements() {
        withObservationTracking {
            _ = environment.store.announcement
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeAnnouncements() }
        }
        handle(reader.next(from: environment.store))
    }

    /// Re-checks what the popup shows whenever the stored items change (read, deleted or expired on
    /// this or another machine).
    private func observeItems() {
        withObservationTracking {
            _ = environment.store.items
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.observeItems()
                self?.pruneShowing()
            }
        }
    }

    /// Ids of the items the store shows as unread right now.
    private func visibleUnreadIDs() -> Set<Item.ID> {
        Set(environment.store.visibleItems.filter { !$0.isRead }.map(\.id))
    }

    /// Drops others the store no longer shows from the open popup. When the item shown is gone too,
    /// the popup closes; otherwise the "+N" line updates, and disappears at 0.
    private func pruneShowing() {
        guard let showing else { return }
        let pruned = PopupPolicy.prune(showing, visibleUnread: visibleUnreadIDs())
        guard case .show = pruned else {
            close(reason: "removed")
            return
        }
        guard pruned != showing else { return }
        render(pruned)
    }

    private func handle(_ announcement: Announcement?) {
        guard let announcement else { return }
        let now = Date()
        let decision = PopupPolicy.decide(
            items: announcement.items,
            settings: environment.store.popupSettings,
            isListOpen: isListOpen(),
            now: now
        )
        switch decision {
        case .none(let reason):
            if reason != .nothingNew {
                log.info("popup.suppressed reason=\(reason.rawValue, privacy: .public)")
            }
        case .show:
            // The announced items are current by definition, even when the store has not caught up.
            let known = visibleUnreadIDs().union(announcement.items.map(\.id))
            let merged = PopupPolicy.merge(current: showing, incoming: decision)
            show(PopupPolicy.prune(merged, visibleUnread: known), now: now)
        }
    }

    // MARK: - Showing and closing

    private func show(_ decision: PopupDecision, now: Date) {
        guard case .show(let item, _) = decision else { return }
        opener = Greeting.opener(previous: lastOpener)
        lastOpener = opener
        render(decision)
        // Resizing replaces the tracking area without reporting an exit, so read the pointer directly.
        pointerIsInside = panel.frame.contains(NSEvent.mouseLocation)
        panel.orderFrontRegardless()
        startCountdown(at: now)
        let latency = Int((now.timeIntervalSince(item.createdAt) * 1000).rounded())
        log.info("popup.shown id=\(item.id, privacy: .public) others=\(decision.othersCount, privacy: .public) latency_ms=\(latency, privacy: .public)")
    }

    /// Puts `decision` in the panel without touching the countdown, so a changed "+N" does not restart it.
    private func render(_ decision: PopupDecision) {
        guard case .show(let item, _) = decision else { return }
        showing = decision
        var markKnown: (@MainActor () -> Void)?
        if item.canBeMarkedKnown {
            markKnown = { [weak self] in self?.markKnown(item) }
        }
        panel.setContent(AnyView(PopupContentView(
            item: item,
            opener: opener,
            othersCount: decision.othersCount,
            countdown: countdownModel,
            card: { CardView(item: $0) },
            onOpenItem: { [weak self] in self?.openItem(item) },
            onOpenLink: { [weak self] url in self?.openLink(url, in: item) },
            onShowList: { [weak self] in self?.showList() },
            onClose: { [weak self] in self?.close(reason: "button") },
            onMarkKnown: markKnown
        ).environment(environment.themeClock)))
        panel.place(under: anchor())
    }

    private func close(reason: String) {
        guard showing != nil else { return }
        showing = nil
        countdown = nil
        closeTimer?.invalidate()
        closeTimer = nil
        // A hidden panel reports no exit, so the pointer counts as outside from here on.
        pointerIsInside = false
        panel.orderOut(nil)
        log.info("popup.closed reason=\(reason, privacy: .public)")
    }

    /// Clicking the card reads the item, opens its link when it is safe to open, and closes the popup.
    private func openItem(_ item: Item) {
        environment.store.markRead(item.id)
        if let url = URLPolicy.openableURL(item.url) {
            NSWorkspace.shared.open(url)
        }
        close(reason: "click")
    }

    /// Clicking a link inside the card reads the item, opens only that link (already checked by
    /// `URLPolicy`), and closes the popup.
    private func openLink(_ url: URL, in item: Item) {
        environment.store.markRead(item.id)
        NSWorkspace.shared.open(url)
        close(reason: "click")
    }

    /// "Đã thuộc" marks the word known and the item read, then closes the popup like a read item does.
    /// The mark's progress shows on the item's card in the list and the detail window.
    private func markKnown(_ item: Item) {
        environment.store.markKnown(item.id)
        close(reason: "known")
    }

    /// "+N" closes the popup and asks the menu bar to open the item list.
    private func showList() {
        close(reason: "list")
        requestItemList()
    }

    /// Asks the menu bar to open the item list.
    private func requestItemList() {
        NotificationCenter.default.post(name: .openItemListRequested, object: nil)
    }

    // MARK: - Countdown

    private func startCountdown(at now: Date) {
        countdown = PopupCountdown(startingAt: now)
        // New content while the pointer is inside: the fresh countdown waits until the pointer leaves.
        if pointerIsInside {
            countdown?.pause(at: now)
        }
        scheduleCloseTimer(now: now)
    }

    private func pointerInside(_ inside: Bool) {
        pointerIsInside = inside
        guard showing != nil else { return }
        let now = Date()
        if inside {
            countdown?.pause(at: now)
        } else {
            countdown?.resume(at: now)
        }
        scheduleCloseTimer(now: now)
    }

    private func scheduleCloseTimer(now: Date) {
        closeTimer?.invalidate()
        closeTimer = nil
        guard let countdown, !countdown.isPaused else { return }
        let timer = Timer(timeInterval: countdown.remaining(at: now), repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.closeTimerFired() }
        }
        // Common modes keep the countdown running while a menu is open.
        RunLoop.main.add(timer, forMode: .common)
        closeTimer = timer
    }

    private func closeTimerFired() {
        let now = Date()
        guard let countdown else { return }
        if countdown.isExpired(at: now) {
            close(reason: "timeout")
        } else {
            scheduleCloseTimer(now: now)
        }
    }

    // MARK: - Debug

    #if DEBUG
    /// With `OSWIDGET_DEBUG_ANNOUNCE=<seconds>` set, announces one sample item after that many seconds,
    /// so the popup can be checked without the sync engine.
    private func scheduleDebugAnnouncement() {
        guard let value = ProcessInfo.processInfo.environment["OSWIDGET_DEBUG_ANNOUNCE"],
              let seconds = TimeInterval(value), seconds >= 0 else { return }
        Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                let now = Date()
                let item = Item(
                    id: "debug-\(UUID().uuidString.lowercased())",
                    kind: "notification",
                    source: "debug",
                    title: "Mục thử popup",
                    summary: "Mục mẫu do OSWIDGET_DEBUG_ANNOUNCE tạo.",
                    createdAt: now,
                    expiresAt: now.addingTimeInterval(3600)
                )
                self?.environment.store.announce([item])
            }
        }
    }
    #endif
}
