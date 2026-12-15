import Foundation
import Observation

/// The local item store observed by the menu bar list and the popup.
///
/// It holds the items, the event cursor, the queue of user actions not yet sent, the popup settings, the
/// time of the last full sync and the account this Mac is linked to, and persists them to one `store.json` in the `StoreLocation`
/// directory after every change. Every way of applying server state is idempotent (architecture §5):
/// applying the same or an overlapping page of events again gives the same result. After each one, the
/// actions still queued are applied again so unsent user actions are not overwritten by older server
/// state.
@MainActor
@Observable
public final class ItemStore {
    public nonisolated static let fileName = StoreFile.fileName

    /// Every stored item, including deleted ones not yet dropped by a full sync. Views use
    /// `visibleItems`.
    public private(set) var items: [Item] = []
    /// `seq` of the newest event applied, or `nil` before the first full sync.
    public private(set) var cursor: Int64?
    /// User actions applied locally and waiting to be sent, oldest first.
    public private(set) var queue: [PendingAction] = []
    public private(set) var popupSettings: PopupSettings = .default
    public private(set) var lastFullSyncAt: Date?
    /// The account this Mac is linked to, as the server last reported it; `nil` when not linked.
    public private(set) var account: Account?
    /// How the last "Đã thuộc" sent for an item ended, by item id. While the mark is still queued,
    /// `knownState(of:)` reports it as pending instead. Only the done results are persisted, for items
    /// still stored.
    private var knownResults: [String: KnownState] = [:]
    /// The latest batch of new items for the popup. Not persisted.
    public private(set) var announcement: Announcement?
    /// The last few announcements, oldest first, so an observer that runs once after several announcements
    /// in one turn still sees each of them (`announcements(after:)`). Not persisted.
    @ObservationIgnored private var recentAnnouncements: [Announcement] = []
    /// How many announcements `recentAnnouncements` keeps; far more than can land in one turn.
    static let keptAnnouncements = 32

    @ObservationIgnored private let fileURL: URL?
    @ObservationIgnored private let now: @Sendable () -> Date

    /// Creates a store backed by `store.json` in `location`, loading it when present. A file that cannot
    /// be read starts an empty store with no cursor, so the next sync starts from scratch. With a `nil`
    /// location the store keeps everything in memory only.
    public init(location: StoreLocation?, now: @escaping @Sendable () -> Date = { Date() }) {
        self.now = now
        guard let location else {
            fileURL = nil
            return
        }
        do {
            fileURL = StoreFile.url(in: try location.directory())
        } catch {
            Log.store.error("store.directory_failed error=\(String(describing: error), privacy: .public)")
            fileURL = nil
            return
        }
        load()
    }

    /// An in-memory store.
    public convenience init() {
        self.init(location: nil)
    }

    /// The store the running app uses, in the App Group container. When the container is unavailable
    /// the store runs in memory and syncs from scratch on every launch.
    public static func live() -> ItemStore {
        do {
            return ItemStore(location: try StoreLocation.appGroup())
        } catch {
            Log.store.error("store.location_unavailable error=\(String(describing: error), privacy: .public)")
            return ItemStore(location: nil)
        }
    }

    // MARK: - Reading

    /// Items to show: not deleted, not expired, newest first.
    public var visibleItems: [Item] {
        let now = now()
        return items.filter { $0.isVisible(at: now) }.sorted(by: Self.newestFirst)
    }

    public var unreadCount: Int {
        let now = now()
        return items.count(where: { $0.isVisible(at: now) && !$0.isRead })
    }

    public func item(id: String) -> Item? {
        items.first { $0.id == id }
    }

    // MARK: - Applying server state

    /// Applies one page of `GET /events` in order and returns the items that are new to the store and,
    /// after the whole page, still unread and visible, newest first. An item created and then read or
    /// deleted within the page is not returned. Events for unknown items (other than `item.created`) and
    /// events of unknown types are ignored; `item.created` without an item is ignored. The cursor only
    /// moves forward, to the largest `seq` in the page.
    @discardableResult
    public func apply(events: [ServerEvent]) -> [Item] {
        guard !events.isEmpty else { return [] }
        let knownBefore = Set(items.map(\.id))
        var created: Set<String> = []
        var index = Dictionary(uniqueKeysWithValues: items.enumerated().map { ($1.id, $0) })

        for event in events.sorted(by: { $0.seq < $1.seq }) {
            switch event.type {
            case .created:
                guard let item = event.item else { continue }
                if let position = index[item.id] {
                    items[position] = item
                } else {
                    index[item.id] = items.count
                    items.append(item)
                }
                created.insert(item.id)
            case .read:
                guard let position = index[event.itemId], items[position].readAt == nil else { continue }
                items[position].readAt = event.createdAt ?? now()
            case .unread:
                guard let position = index[event.itemId] else { continue }
                items[position].readAt = nil
            case .deleted:
                guard let position = index[event.itemId], items[position].deletedAt == nil else { continue }
                items[position].deletedAt = event.createdAt ?? now()
            case .other:
                continue
            }
        }

        if let maxSeq = events.map(\.seq).max() {
            cursor = max(cursor ?? maxSeq, maxSeq)
        }
        reapplyQueue()

        let now = now()
        let fresh = items.filter {
            created.contains($0.id) && !knownBefore.contains($0.id) && $0.isVisible(at: now) && !$0.isRead
        }
        save()
        return fresh.sorted(by: Self.newestFirst)
    }

    /// Replaces the stored items with the full list from `GET /items` (first sync and periodic
    /// reconciliation). Items missing from the list are dropped; the others take the server's state.
    /// Local items exist only on this Mac, so they are kept and placed after the server items. The
    /// cursor becomes `max(cursor, seq)`. Nothing is returned for the popup.
    public func replaceAll(items serverItems: [Item], seq: Int64) {
        var seen: Set<String> = []
        let local = items.filter(\.isLocal)
        items = serverItems.filter { !$0.isLocal && seen.insert($0.id).inserted } + local
        cursor = max(cursor ?? seq, seq)
        lastFullSyncAt = now()
        reapplyQueue()
        save()
    }

    /// Publishes new items for the popup. Called once per sync round; an empty list is ignored.
    public func announce(_ newItems: [Item]) {
        guard !newItems.isEmpty else { return }
        let next = Announcement(
            serial: (announcement?.serial ?? 0) + 1,
            items: newItems.sorted(by: Self.newestFirst)
        )
        recentAnnouncements.append(next)
        if recentAnnouncements.count > Self.keptAnnouncements {
            recentAnnouncements.removeFirst(recentAnnouncements.count - Self.keptAnnouncements)
        }
        announcement = next
    }

    /// The kept announcements with a serial above `serial`, oldest first; all kept ones for `nil`.
    /// Observation reports a change once per registration, so two announcements in one turn, such as a
    /// sync round and a reminder fire, reach an observer as one change: it reads them all here.
    public func announcements(after serial: Int?) -> [Announcement] {
        guard let serial else { return recentAnnouncements }
        return recentAnnouncements.filter { $0.serial > serial }
    }

    // MARK: - Local reminders

    /// Fires a reminder: upserts its one row `local-reminder-<id>` as an unread notification created now,
    /// saves, and announces it to the popup. A row the user deleted comes back unread.
    ///
    /// The row keeps the reminder's markdown text in its body only, with an empty summary: every surface
    /// draws the summary and then the body's text, so storing it in both showed it twice. Empty text
    /// leaves no body, so the row shows its title alone.
    public func fireReminder(id: UUID, title: String, text: String) {
        fire([(id, title, text)])
    }

    /// Fires every reminder due at one moment the way `fireReminder` fires one, with one save and one
    /// announcement for all of them, as a sync round announces all its new items at once: the popup
    /// shows one and counts the rest. Nothing happens for an empty list.
    public func fireReminders(_ reminders: [Reminder]) {
        fire(reminders.map { ($0.id, $0.title, $0.text) })
    }

    private func fire(_ reminders: [(id: UUID, title: String, text: String)]) {
        guard !reminders.isEmpty else { return }
        let rows = reminders.map { reminder in
            Item(
                id: Item.localReminderPrefix + reminder.id.uuidString.lowercased(),
                kind: "notification",
                source: "Nhắc nhở",
                priority: "normal",
                title: reminder.title,
                summary: "",
                body: reminder.text.isEmpty ? nil : .object(["text": .string(reminder.text)]),
                createdAt: now()
            )
        }
        for row in rows {
            if let position = items.firstIndex(where: { $0.id == row.id }) {
                items[position] = row
            } else {
                items.append(row)
            }
        }
        save()
        announce(rows)
    }

    /// Changes the title and text of a reminder's existing row in place, keeping its read state and
    /// order. Does nothing when the reminder has not fired yet.
    public func updateReminderItem(id: UUID, title: String, text: String) {
        let rowId = Item.localReminderPrefix + id.uuidString.lowercased()
        guard let position = items.firstIndex(where: { $0.id == rowId }) else { return }
        items[position].title = title
        items[position].summary = ""
        items[position].body = text.isEmpty ? nil : .object(["text": .string(text)])
        save()
    }

    /// Drops a reminder's row entirely, for a reminder deleted in Settings.
    public func removeReminderItem(id: UUID) {
        let rowId = Item.localReminderPrefix + id.uuidString.lowercased()
        guard items.contains(where: { $0.id == rowId }) else { return }
        items.removeAll { $0.id == rowId }
        save()
    }

    // MARK: - User actions

    public func markRead(_ id: String) {
        enqueue(itemId: id, operation: .read(true))
    }

    public func markUnread(_ id: String) {
        enqueue(itemId: id, operation: .read(false))
    }

    public func delete(_ id: String) {
        enqueue(itemId: id, operation: .delete)
    }

    /// Marks a vocab item's word as known on the server ("Đã thuộc") and reads the item, as the read
    /// button does. Nothing is hidden: the card shows the mark's state from `knownState(of:)`. Items
    /// that are not vocab, local items and deleted items are left alone.
    public func markKnown(_ id: String) {
        guard let item = item(id: id), !item.isDeleted, item.canBeMarkedKnown else { return }
        knownResults[id] = nil
        if !item.isRead { enqueue(itemId: id, operation: .read(true)) }
        enqueue(itemId: id, operation: .known)
    }

    /// Where the item's "Đã thuộc" stands: pending while queued, then done or failed; `nil` when it was
    /// never pressed. A done mark survives a relaunch; a failed one lasts for this session only.
    public func knownState(of id: String) -> KnownState? {
        if queue.contains(where: { $0.itemId == id && $0.operation == .known }) { return .pending }
        return knownResults[id]
    }

    /// Records the result of sending `action`. Done and rejected actions leave the queue; an action that
    /// was replaced while it was being sent is left alone.
    public func complete(_ action: PendingAction, outcome: QueueOutcome) {
        if outcome == .rejected {
            Log.store.error("store.action_rejected id=\(action.itemId, privacy: .public)")
        }
        guard outcome.removesAction, let position = queue.firstIndex(where: { $0.id == action.id }) else { return }
        queue.remove(at: position)
        if action.operation == .known {
            knownResults[action.itemId] = outcome == .done ? .done : .failed
        }
        save()
    }

    // MARK: - Widget actions

    /// Applies the actions waiting in `inbox` in order, through the same rules as the buttons in the
    /// app, then removes their files and any corrupt ones. Returns how many actions changed the store.
    ///
    /// An action for an unknown or deleted item, or a read for an item already read, changes nothing.
    /// Files are removed only after the store is saved, so if the app dies in between the next drain
    /// finds the same files and applying them again leaves the store as it is. Each action keeps the
    /// time of the tap, so the store ends up equal to what the widget showed while it waited.
    @discardableResult
    public func drain(_ inbox: ActionInbox) -> Int {
        let contents = inbox.contents()
        var applied = 0
        for action in contents.actions {
            guard let item = item(id: action.itemId), !item.isDeleted else { continue }
            switch action.operation {
            case .markRead:
                guard !item.isRead else { continue }
                enqueue(itemId: action.itemId, operation: .read(true), at: action.createdAt)
            case .delete:
                enqueue(itemId: action.itemId, operation: .delete, at: action.createdAt)
            }
            applied += 1
        }
        inbox.remove(contents.actions.map(\.id))
        inbox.removeCorrupt(contents.corrupt)
        return applied
    }

    // MARK: - Account

    /// Records the account the server reported, or `nil` when it refused this Mac. Saves only on a change.
    public func setAccount(_ account: Account?) {
        guard account != self.account else { return }
        self.account = account
        save()
    }

    /// Forgets the account and everything synced from it: the server items, the queued actions, the
    /// cursor and the time of the last full sync, so another account linked later never inherits them.
    /// Local reminder rows belong to this Mac and stay.
    public func clearAccount() {
        account = nil
        items.removeAll { !$0.isLocal }
        queue.removeAll()
        knownResults.removeAll()
        cursor = nil
        lastFullSyncAt = nil
        save()
    }

    // MARK: - Popup settings

    public func setPopup(kind: String, enabled: Bool) {
        setPopup(.kind(kind), enabled: enabled)
    }

    public func setPopup(_ key: PopupKey, enabled: Bool) {
        popupSettings.set(key, enabled: enabled)
        save()
    }

    public func setQuietMode(_ on: Bool) {
        popupSettings.quietMode = on
        save()
    }

    // MARK: - Queue

    private func enqueue(itemId: String, operation: PendingAction.Operation, at time: Date? = nil) {
        // A deleted item takes no further actions: delete wins over read, even after the delete was sent.
        guard let item = item(id: itemId), !item.isDeleted else { return }
        // A local item has no server copy: apply the change here and never queue it.
        if item.isLocal {
            applyLocal(operation, at: time ?? now(), to: item.id)
            save()
            return
        }
        let pending = queue.filter { $0.itemId == itemId }
        // A known mark is independent of the read state and of a later delete, so neither replaces it.
        switch operation {
        case .delete:
            if pending.contains(where: { $0.operation == .delete }) { return }
            queue.removeAll { $0.itemId == itemId && $0.operation != .known }
        case .read:
            // Delete wins over read: nothing to send after a delete.
            if pending.contains(where: { $0.operation == .delete }) { return }
            queue.removeAll { $0.itemId == itemId && $0.operation != .known }
        case .known:
            if pending.contains(where: { $0.operation == .known }) { return }
        }
        queue.append(PendingAction(itemId: itemId, operation: operation, createdAt: time ?? now()))
        reapplyQueue()
        save()
    }

    private func applyLocal(_ operation: PendingAction.Operation, at time: Date, to id: String) {
        guard let position = items.firstIndex(where: { $0.id == id }) else { return }
        switch operation {
        case .read(true):
            if items[position].readAt == nil { items[position].readAt = time }
        case .read(false):
            items[position].readAt = nil
        case .delete:
            items[position].deletedAt = time
        case .known:
            break
        }
    }

    private func reapplyQueue() {
        for action in queue {
            guard let position = items.firstIndex(where: { $0.id == action.itemId }) else { continue }
            switch action.operation {
            case .read(true):
                if items[position].readAt == nil { items[position].readAt = action.createdAt }
            case .read(false):
                items[position].readAt = nil
            case .delete:
                if items[position].deletedAt == nil { items[position].deletedAt = action.createdAt }
            case .known:
                continue
            }
        }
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
            Log.store.error("store.read_failed error=\(String(describing: error), privacy: .public)")
            return
        }
        do {
            let file = try StoreFile.decode(data)
            items = file.items
            cursor = file.cursor
            queue = file.queue
            popupSettings = file.popupSettings
            lastFullSyncAt = file.lastFullSyncAt
            account = file.account
            let stored = Set(items.map(\.id))
            knownResults = Dictionary(
                file.knownItemIds.filter(stored.contains).map { ($0, KnownState.done) },
                uniquingKeysWith: { first, _ in first }
            )
        } catch {
            Log.store.error("store.file_corrupt starting_empty=true")
        }
    }

    /// Writes the store atomically. Expired items are dropped from memory and file first.
    private func save() {
        let now = now()
        items.removeAll { $0.isExpired(at: now) }
        let stored = Set(items.map(\.id))
        knownResults = knownResults.filter { stored.contains($0.key) }
        guard let fileURL else { return }
        let knownItemIds = knownResults.filter { $0.value == .done }.keys.sorted()
        let file = StoreFile(
            cursor: cursor, items: items, queue: queue, popupSettings: popupSettings, lastFullSyncAt: lastFullSyncAt,
            account: account, knownItemIds: knownItemIds
        )
        do {
            let data = try file.encoded()
            try data.write(to: fileURL, options: .atomic)
        } catch {
            Log.store.error("store.write_failed error=\(String(describing: error), privacy: .public)")
        }
    }

    fileprivate nonisolated static func newestFirst(_ a: Item, _ b: Item) -> Bool {
        a.createdAt != b.createdAt ? a.createdAt > b.createdAt : a.id > b.id
    }
}

/// Where an item's "Đã thuộc" stands.
public enum KnownState: Sendable, Hashable {
    /// Queued, not yet accepted by the server.
    case pending
    /// The server recorded the word as known.
    case done
    /// The server refused the mark, for example because the item is not this account's vocab item.
    case failed
}

extension KnownState {
    /// What the card shows in place of the "Đã thuộc" button.
    public var label: String {
        switch self {
        case .pending: "Đang đánh dấu…"
        case .done: "Đã thuộc ✓"
        case .failed: "Không đánh dấu được từ này"
        }
    }
}

extension Item {
    /// Whether the card offers "Đã thuộc": only a synced vocab item, never a local reminder row.
    public var canBeMarkedKnown: Bool {
        guard !isLocal, case .vocab = content else { return false }
        return true
    }
}

/// A batch of new items for the popup. `serial` grows with every announcement so observers can tell two
/// announcements with the same items apart.
public struct Announcement: Sendable, Hashable {
    public let serial: Int
    /// Newest first.
    public let items: [Item]

    public init(serial: Int, items: [Item]) {
        self.serial = serial
        self.items = items
    }

    /// Several announcements as one, the way one sync round with several new items is announced: the
    /// last serial and every item once, newest first. An item in more than one keeps its latest version.
    /// `nil` for an empty list.
    public static func combined(_ announcements: [Announcement]) -> Announcement? {
        guard let last = announcements.last else { return nil }
        guard announcements.count > 1 else { return last }
        var byID: [Item.ID: Item] = [:]
        for announcement in announcements {
            for item in announcement.items { byID[item.id] = item }
        }
        return Announcement(serial: last.serial, items: byID.values.sorted(by: ItemStore.newestFirst))
    }
}

/// Reads every announcement an observer has not seen yet, for the popup and the item list. Reading
/// only `ItemStore.announcement` would lose all but the last of several announcements made in one turn.
@MainActor
public struct AnnouncementReader {
    /// The serial of the last announcement read.
    public private(set) var lastSerial: Int?

    /// Starts after `serial`; `nil` reads every announcement the store still keeps.
    public init(after serial: Int? = nil) {
        lastSerial = serial
    }

    /// Every announcement after the last one read, combined into one, or `nil` when there is none.
    public mutating func next(from store: ItemStore) -> Announcement? {
        guard let combined = Announcement.combined(store.announcements(after: lastSerial)) else { return nil }
        lastSerial = combined.serial
        return combined
    }
}
