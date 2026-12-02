import Foundation
import Testing
@testable import OSWidgetKit

@MainActor
@Suite("Local reminder items")
struct LocalReminderItemTests {
    private let reminder = UUID()
    private var rowId: String { Item.localReminderPrefix + reminder.uuidString.lowercased() }

    private func localRows(_ store: ItemStore) -> [Item] {
        store.items.filter(\.isLocal)
    }

    @Test func fireCreatesOneUnreadRowAndAnnouncesIt() throws {
        let store = ItemStore(location: nil, now: TestClock().function)
        store.fireReminder(id: reminder, title: "Nhìn xa 6 m", text: "Nhìn ra xa 20 giây")

        let row = try #require(store.item(id: rowId))
        #expect(localRows(store).count == 1)
        #expect(row.kind == "notification")
        #expect(row.source == "Nhắc nhở")
        #expect(row.priority == "normal")
        #expect(row.title == "Nhìn xa 6 m")
        #expect(row.content == .notification(text: "Nhìn ra xa 20 giây"))
        #expect(row.readAt == nil && row.deletedAt == nil && row.expiresAt == nil)
        #expect(row.createdAt == TestData.now)
        #expect(store.announcement?.serial == 1)
        #expect(store.announcement?.items == [row])
    }

    @Test func emptyTextHasNoBody() throws {
        let store = ItemStore(location: nil, now: TestClock().function)
        store.fireReminder(id: reminder, title: "Uống nước", text: "")
        #expect(try #require(store.item(id: rowId)).body == nil)
    }

    /// Every card draws `summary` and then the notification text, so the reminder's text lives in one of
    /// them only: the body, which is markdown like the reminder's text.
    @Test func firedTextIsStoredOnceInTheBody() throws {
        let store = ItemStore(location: nil, now: TestClock().function)
        store.fireReminder(id: reminder, title: "Nhìn xa 6 m", text: "Nhìn ra xa 20 giây")
        let row = try #require(store.item(id: rowId))
        #expect(row.summary.isEmpty)
        #expect(row.content == .notification(text: "Nhìn ra xa 20 giây"))
        #expect(CompactCardView.detail(for: row) == "Nhìn ra xa 20 giây")
    }

    @Test func emptyTextLeavesOnlyTheTitle() throws {
        let store = ItemStore(location: nil, now: TestClock().function)
        store.fireReminder(id: reminder, title: "Uống nước", text: "")
        let row = try #require(store.item(id: rowId))
        #expect(row.summary.isEmpty)
        #expect(row.content == .notification(text: nil))
        #expect(CompactCardView.detail(for: row) == nil)
    }

    @Test func editedTextIsStoredOnceInTheBody() throws {
        let store = ItemStore(location: nil, now: TestClock().function)
        store.fireReminder(id: reminder, title: "t", text: "cũ")
        store.updateReminderItem(id: reminder, title: "t", text: "mới")
        let row = try #require(store.item(id: rowId))
        #expect(row.summary.isEmpty)
        #expect(row.content == .notification(text: "mới"))
    }

    @Test func secondFireReplacesTheRowAsNewestUnreadWithANewSerial() throws {
        let clock = TestClock()
        let store = ItemStore(location: nil, now: clock.function)
        store.replaceAll(items: [TestData.item("server", createdSecondsAgo: 30)], seq: 1)
        store.fireReminder(id: reminder, title: "Nhìn xa", text: "một")
        store.markRead(rowId)
        clock.advance(by: 1200)
        store.fireReminder(id: reminder, title: "Nhìn xa", text: "hai")

        #expect(localRows(store).count == 1)
        let row = try #require(store.item(id: rowId))
        #expect(row.readAt == nil)
        #expect(row.createdAt == clock.now)
        #expect(row.content == .notification(text: "hai"))
        #expect(store.visibleItems.first?.id == rowId)
        #expect(store.announcement?.serial == 2)
    }

    @Test func remindersFiredTogetherMakeOneAnnouncement() throws {
        let store = ItemStore(location: nil, now: TestClock().function)
        let first = Reminder(title: "Nhìn xa", text: "một", schedule: .activeUse(minutes: 20))
        let second = Reminder(title: "Uống nước", text: "", schedule: .activeUse(minutes: 20))
        store.fireReminders([first, second])

        let ids = [first.id, second.id].map { Item.localReminderPrefix + $0.uuidString.lowercased() }
        #expect(localRows(store).count == 2)
        #expect(store.announcement?.serial == 1)
        #expect(Set(try #require(store.announcement).items.map(\.id)) == Set(ids))
        let decision = PopupPolicy.decide(
            items: try #require(store.announcement).items, settings: .default, isListOpen: false, now: TestData.now
        )
        #expect(decision.othersCount == 1)
    }

    @Test func firingNoRemindersAnnouncesNothing() {
        let store = ItemStore(location: nil, now: TestClock().function)
        store.fireReminders([])
        #expect(store.items.isEmpty)
        #expect(store.announcement == nil)
    }

    @Test func fullSyncKeepsLocalRowsAndDropsServerOnes() {
        let store = ItemStore(location: nil, now: TestClock().function)
        store.replaceAll(items: [TestData.item("old")], seq: 1)
        store.fireReminder(id: reminder, title: "t", text: "x")

        store.replaceAll(items: [], seq: 2)
        #expect(store.items.map(\.id) == [rowId])

        store.replaceAll(items: [TestData.item("new")], seq: 3)
        #expect(store.items.map(\.id) == ["new", rowId])
        #expect(store.queue.isEmpty)
    }

    @Test func serverListCannotReplaceALocalRow() throws {
        let store = ItemStore(location: nil, now: TestClock().function)
        store.fireReminder(id: reminder, title: "mine", text: "x")
        store.replaceAll(items: [TestData.item(rowId)], seq: 1)
        #expect(store.items.map(\.id) == [rowId])
        #expect(try #require(store.item(id: rowId)).title == "mine")
    }

    @Test func readUnreadAndDeleteApplyDirectlyWithoutQueueing() throws {
        let store = ItemStore(location: nil, now: TestClock().function)
        store.fireReminder(id: reminder, title: "t", text: "x")

        store.markRead(rowId)
        #expect(try #require(store.item(id: rowId)).isRead)
        store.markUnread(rowId)
        #expect(try #require(store.item(id: rowId)).isRead == false)
        store.markRead(rowId)
        store.delete(rowId)
        #expect(try #require(store.item(id: rowId)).isDeleted)
        #expect(store.queue.isEmpty)
        #expect(store.visibleItems.isEmpty)
    }

    @Test func widgetActionsOnALocalRowChangeItAndLeaveTheQueueEmpty() throws {
        let dir = TempStoreDirectory()
        defer { dir.remove() }
        let store = ItemStore(location: dir.location, now: TestClock().function)
        store.fireReminder(id: reminder, title: "t", text: "x")
        let inbox = ActionInbox(location: dir.location)

        try inbox.submit(WidgetAction(itemId: rowId, operation: .markRead, createdAt: TestData.now))
        #expect(store.drain(inbox) == 1)
        #expect(try #require(store.item(id: rowId)).isRead)
        #expect(store.queue.isEmpty)

        try inbox.submit(WidgetAction(itemId: rowId, operation: .delete, createdAt: TestData.now))
        #expect(store.drain(inbox) == 1)
        #expect(try #require(store.item(id: rowId)).isDeleted)
        #expect(store.queue.isEmpty)
        #expect(inbox.pending().isEmpty)
    }

    @Test func afterDeleteANewFireBringsTheRowBackUnread() throws {
        let clock = TestClock()
        let store = ItemStore(location: nil, now: clock.function)
        store.fireReminder(id: reminder, title: "t", text: "x")
        store.delete(rowId)
        #expect(store.visibleItems.isEmpty)

        clock.advance(by: 600)
        store.fireReminder(id: reminder, title: "t", text: "x")
        let row = try #require(store.item(id: rowId))
        #expect(row.deletedAt == nil && row.readAt == nil)
        #expect(store.visibleItems.map(\.id) == [rowId])
        #expect(localRows(store).count == 1)
    }

    @Test func updateKeepsReadStateAndCreationTime() throws {
        let clock = TestClock()
        let store = ItemStore(location: nil, now: clock.function)
        store.fireReminder(id: reminder, title: "cũ", text: "cũ")
        store.markRead(rowId)
        let before = try #require(store.item(id: rowId))
        clock.advance(by: 300)

        store.updateReminderItem(id: reminder, title: "mới", text: "nội dung mới")
        let after = try #require(store.item(id: rowId))
        #expect(after.title == "mới")
        #expect(after.content == .notification(text: "nội dung mới"))
        #expect(after.readAt == before.readAt && after.readAt != nil)
        #expect(after.createdAt == before.createdAt)
        #expect(store.announcement?.serial == 1)
    }

    @Test func updateOfAReminderThatNeverFiredDoesNothing() {
        let store = ItemStore(location: nil, now: TestClock().function)
        store.updateReminderItem(id: reminder, title: "t", text: "x")
        #expect(store.items.isEmpty)
    }

    @Test func removeDropsTheRowEntirely() {
        let store = ItemStore(location: nil, now: TestClock().function)
        store.replaceAll(items: [TestData.item("server")], seq: 1)
        store.fireReminder(id: reminder, title: "t", text: "x")
        store.removeReminderItem(id: reminder)
        #expect(store.items.map(\.id) == ["server"])
        #expect(store.item(id: rowId) == nil)
    }

    @Test func rowSurvivesReloadAndTheWidgetReaderSeesIt() throws {
        let dir = TempStoreDirectory()
        defer { dir.remove() }
        let clock = TestClock()
        let store = ItemStore(location: dir.location, now: clock.function)
        store.fireReminder(id: reminder, title: "Nhìn xa", text: "x")

        let reloaded = ItemStore(location: dir.location, now: clock.function)
        #expect(try #require(reloaded.item(id: rowId)).title == "Nhìn xa")
        #expect(reloaded.queue.isEmpty)

        let contents = try #require(StoreReader.read(location: dir.location))
        #expect(contents.items.map(\.id) == [rowId])
    }

    @Test func serverIdsAreNeverLocal() {
        #expect(!TestData.item(UUID().uuidString.lowercased()).isLocal)
        #expect(TestData.item(rowId).isLocal)
    }

    @Test func popupKeyIsTheLocalSwitchForLocalItemsAndKindOtherwise() {
        #expect(TestData.item(rowId).popupKey == .localReminders)
        #expect(TestData.item("a", kind: "notification").popupKey == .kind("notification"))
        #expect(TestData.item("b", kind: "vocab").popupKey == .kind("vocab"))
        #expect(TestData.item("c", kind: "reminder").popupKey == .kind("reminder"))
    }

    /// A server kind named like the local switch's old name has a switch of its own.
    @Test func serverKindNamedReminderDoesNotShareTheLocalSwitch() {
        let row = TestData.item(rowId)
        let server = TestData.item("server", kind: "reminder")
        var settings = PopupSettings.default
        settings.set(.localReminders, enabled: false)
        #expect(PopupPolicy.decide(items: [server], settings: settings, isListOpen: false, now: TestData.now) == .show(newest: server, others: []))
        #expect(PopupPolicy.decide(items: [row], settings: settings, isListOpen: false, now: TestData.now) == .none(reason: .kind))

        settings = .default
        settings.setKind("reminder", enabled: false)
        #expect(PopupPolicy.decide(items: [row], settings: settings, isListOpen: false, now: TestData.now) == .show(newest: row, others: []))
        #expect(PopupPolicy.decide(items: [server], settings: settings, isListOpen: false, now: TestData.now) == .none(reason: .kind))
    }

    @Test func reminderPopupIgnoresTheNotificationToggle() {
        let row = TestData.item(rowId)
        var settings = PopupSettings.default
        settings.setKind("notification", enabled: false)
        let decision = PopupPolicy.decide(items: [row], settings: settings, isListOpen: false, now: TestData.now)
        #expect(decision == .show(newest: row, others: []))
    }

    @Test func reminderToggleSilencesOnlyReminders() {
        let row = TestData.item(rowId)
        let server = TestData.item("server")
        var settings = PopupSettings.default
        settings.set(.localReminders, enabled: false)
        #expect(PopupPolicy.decide(items: [row], settings: settings, isListOpen: false, now: TestData.now) == .none(reason: .kind))
        #expect(PopupPolicy.decide(items: [row, server], settings: settings, isListOpen: false, now: TestData.now) == .show(newest: server, others: []))
    }

    // MARK: - Stored popup switch

    /// A file from before the local switch had its own field keeps the operator's choice: `reminder` in
    /// `disabled_kinds` becomes `remindersEnabled == false` and leaves the kinds.
    @Test(arguments: [true, false])
    func legacyReminderEntryMovesToTheLocalSwitch(wasDisabled: Bool) throws {
        let kinds = wasDisabled ? #"["reminder", "vocab"]"# : #"["vocab"]"#
        let json = #"{"disabled_kinds": \#(kinds), "quiet_mode": true}"#
        let settings = try JSONDecoder().decode(PopupSettings.self, from: Data(json.utf8))
        #expect(settings == PopupSettings(disabledKinds: ["vocab"], remindersEnabled: !wasDisabled, quietMode: true))
    }

    @Test func storedFieldWinsAndReminderIsThenAServerKind() throws {
        let json = #"{"disabled_kinds": ["reminder"], "reminders_enabled": true, "quiet_mode": false}"#
        let settings = try JSONDecoder().decode(PopupSettings.self, from: Data(json.utf8))
        #expect(settings.remindersEnabled)
        #expect(!settings.isEnabled(kind: "reminder"))
        let off = try JSONDecoder().decode(PopupSettings.self, from: Data(#"{"disabled_kinds": [], "reminders_enabled": false}"#.utf8))
        #expect(!off.isEnabled(.localReminders))
    }

    /// The store loads the old shape, keeps the switch off through a save and writes the new field.
    @Test func legacyStoreFileKeepsTheReminderSwitchOffAcrossASave() throws {
        let dir = TempStoreDirectory()
        defer { dir.remove() }
        try FileManager.default.createDirectory(at: dir.url, withIntermediateDirectories: true)
        let legacy = #"{"version": 1, "cursor": 7, "items": [], "queue": [], "popup_settings": {"disabled_kinds": ["reminder"], "quiet_mode": false}}"#
        try Data(legacy.utf8).write(to: dir.storeFile)

        let store = ItemStore(location: dir.location, now: TestClock().function)
        #expect(store.popupSettings == PopupSettings(disabledKinds: [], remindersEnabled: false, quietMode: false))
        store.setPopup(kind: "vocab", enabled: false)

        let reloaded = ItemStore(location: dir.location, now: TestClock().function)
        #expect(reloaded.popupSettings == PopupSettings(disabledKinds: ["vocab"], remindersEnabled: false, quietMode: false))
        let written = try JSONSerialization.jsonObject(with: Data(contentsOf: dir.storeFile)) as? [String: Any]
        let popup = try #require(written?["popup_settings"] as? [String: Any])
        #expect(popup["reminders_enabled"] as? Bool == false)
        #expect(popup["disabled_kinds"] as? [String] == ["vocab"])
    }
}
