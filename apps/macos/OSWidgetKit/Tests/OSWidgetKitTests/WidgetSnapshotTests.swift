import Foundation
import Testing
@testable import OSWidgetKit

@Suite("Widget snapshot")
struct WidgetSnapshotTests {
    private let now = TestData.now

    /// Eight unread items, `i0` newest, each expiring an hour after it was created.
    private func eight() -> [Item] {
        (0..<8).map { (index: Int) -> Item in
            let age = TimeInterval(10 * (index + 1))
            let expiresIn = TimeInterval(3600 - 10 * index)
            return TestData.item("i\(index)", createdSecondsAgo: age, expiresIn: expiresIn)
        }
    }

    private func action(_ id: String, _ operation: WidgetAction.Operation, secondsAgo: TimeInterval = 5) -> WidgetAction {
        WidgetAction(itemId: id, operation: operation, createdAt: now.addingTimeInterval(-secondsAgo))
    }

    @Test func newestFirstCutAtTheLimitKeepingReadItems() {
        var items = eight().shuffled()
        let position = items.firstIndex { $0.id == "i1" }!
        items[position].readAt = now

        let snapshot = WidgetSnapshot.make(items: items, pending: [], now: now)
        #expect(snapshot.items.map(\.id) == ["i0", "i1", "i2", "i3", "i4", "i5"])
        #expect(snapshot.items[1].isRead)
        #expect(WidgetSnapshot.make(items: items, pending: [], now: now, limit: 3).items.map(\.id) == ["i0", "i1", "i2"])
    }

    @Test func sameCreationTimeOrdersByIdDescending() {
        let items = [TestData.item("a", createdSecondsAgo: 10), TestData.item("c", createdSecondsAgo: 10), TestData.item("b", createdSecondsAgo: 10)]
        #expect(WidgetSnapshot.make(items: items, pending: [], now: now).items.map(\.id) == ["c", "b", "a"])
    }

    @Test func dropsDeletedAndExpiredAndCountsUnreadBeyondTheLimit() {
        let items = eight() + [
            TestData.item("gone", createdSecondsAgo: 1, deleted: true),
            TestData.item("stale", createdSecondsAgo: 2, expiresIn: -1),
            TestData.item("old-read", createdSecondsAgo: 500, expiresIn: 60, read: true),
        ]
        let snapshot = WidgetSnapshot.make(items: items, pending: [], now: now)
        #expect(!snapshot.items.contains { $0.id == "gone" || $0.id == "stale" })
        #expect(snapshot.unreadCount == 8)
        // The earliest expiry among every visible item, including those past the limit.
        #expect(snapshot.nextExpiry == now.addingTimeInterval(60))
    }

    @Test func noExpiryWhenNoVisibleItemExpires() {
        let snapshot = WidgetSnapshot.make(items: [TestData.item("a", expiresIn: nil)], pending: [], now: now)
        #expect(snapshot.nextExpiry == nil)
        #expect(WidgetSnapshot.make(items: [], pending: [], now: now) == .empty)
    }

    @Test func pendingActionsAreLaidOverTheItems() {
        let pending = [action("i0", .delete), action("i1", .markRead, secondsAgo: 3), action("unknown", .delete), action("unknown", .markRead)]
        let snapshot = WidgetSnapshot.make(items: eight(), pending: pending, now: now)

        #expect(snapshot.items.map(\.id) == ["i1", "i2", "i3", "i4", "i5", "i6"])
        #expect(snapshot.items[0].readAt == now.addingTimeInterval(-3))
        #expect(snapshot.unreadCount == 6)
    }

    @Test func pendingReadKeepsAnEarlierReadTime() {
        let read = TestData.item("a", read: true)
        let snapshot = WidgetSnapshot.make(items: [read], pending: [action("a", .markRead)], now: now)
        #expect(snapshot.items[0].readAt == read.readAt)
    }

    @Test func pendingReadThenDeleteHidesTheItem() {
        let snapshot = WidgetSnapshot.make(items: eight(), pending: [action("i0", .markRead, secondsAgo: 9), action("i0", .delete, secondsAgo: 4)], now: now)
        #expect(snapshot.items.first?.id == "i1")
        #expect(snapshot.unreadCount == 7)
    }

    @Test func equalAcrossTimeAndChangedOnlyByWhatTheWidgetShows() {
        let items = eight()
        let first = WidgetSnapshot.make(items: items, pending: [], now: now)
        #expect(WidgetSnapshot.make(items: items, pending: [], now: now.addingTimeInterval(600)) == first)

        var readInTopSix = items
        readInTopSix[3].readAt = now
        #expect(WidgetSnapshot.make(items: readInTopSix, pending: [], now: now) != first)

        // The seventh item is not shown: changing it, or removing it once it is read, leaves the
        // snapshot as it was.
        var readSeventh = items
        readSeventh[6].readAt = now
        let base = WidgetSnapshot.make(items: readSeventh, pending: [], now: now)
        var changedSeventh = readSeventh
        changedSeventh[6].title = "edited"
        changedSeventh[6].summary = "edited"
        #expect(WidgetSnapshot.make(items: changedSeventh, pending: [], now: now) == base)
        #expect(WidgetSnapshot.make(items: readSeventh, pending: [action("i6", .delete)], now: now) == base)

        // Reading an unread seventh item changes only the unread count, which the widget shows.
        let readOutside = WidgetSnapshot.make(items: items, pending: [action("i6", .markRead)], now: now)
        #expect(readOutside.items == first.items && readOutside.unreadCount == first.unreadCount - 1)
    }

    @Test func roundTripsThroughJSON() throws {
        let snapshot = WidgetSnapshot.make(items: eight(), pending: [action("i2", .markRead)], now: now)
        let data = try ServerJSON.makeEncoder().encode(snapshot)
        #expect(try ServerJSON.makeDecoder().decode(WidgetSnapshot.self, from: data) == snapshot)
    }

    // MARK: Latest vocab

    private func vocab(_ id: String, word: String = "serendipity", createdSecondsAgo: TimeInterval, expiresIn: TimeInterval? = 3600, read: Bool = false, deleted: Bool = false) -> Item {
        var item = TestData.item(id, kind: "vocab", createdSecondsAgo: createdSecondsAgo, expiresIn: expiresIn, read: read, deleted: deleted)
        item.body = .object([
            "word": .string(word),
            "ipa": .string("/ˌser.ənˈdɪp.ə.ti/"),
            "pos": .string("noun"),
            "meanings": .array([.object(["definition": .string("sự tình cờ may mắn")])]),
        ])
        return item
    }

    @Test func latestVocabIsCarriedEvenBeyondTheShownItems() {
        let items = eight() + [vocab("v-old", word: "old", createdSecondsAgo: 900), vocab("v-new", word: "new", createdSecondsAgo: 500, read: true)]
        let snapshot = WidgetSnapshot.make(items: items, pending: [], now: now, limit: 1)
        #expect(snapshot.items.map(\.id) == ["i0"])
        #expect(snapshot.latestVocab?.id == "v-new")
    }

    @Test func latestVocabSkipsHiddenAndUndecodableItems() {
        var broken = vocab("v-broken", createdSecondsAgo: 10)
        broken.body = .object(["word": .string("no ipa")])
        let items = [
            broken,
            vocab("v-deleted", createdSecondsAgo: 20, deleted: true),
            vocab("v-expired", createdSecondsAgo: 30, expiresIn: -1),
            vocab("v-pending-delete", createdSecondsAgo: 40),
            vocab("v-shown", createdSecondsAgo: 50),
        ]
        let snapshot = WidgetSnapshot.make(items: items, pending: [action("v-pending-delete", .delete)], now: now)
        #expect(snapshot.latestVocab?.id == "v-shown")
        #expect(WidgetSnapshot.make(items: eight(), pending: [], now: now).latestVocab == nil)
    }

    @Test func aNewVocabBeyondTheShownItemsChangesTheSnapshot() {
        let before = WidgetSnapshot.make(items: eight(), pending: [], now: now)
        let after = WidgetSnapshot.make(items: eight() + [vocab("v", createdSecondsAgo: 900, read: true)], pending: [], now: now)
        #expect(after.items == before.items && after.unreadCount == before.unreadCount)
        #expect(after != before)
    }

    @Test func snapshotSavedBeforeLatestVocabDecodesWithoutIt() throws {
        let json = """
        {"items":[{"body":null,"created_at":"2026-11-23T09:59:00.000000Z","dedupe_key":null,"deleted_at":null,\
        "expires_at":"2026-11-23T11:00:00.000000Z","id":"a","kind":"notification","priority":"normal",\
        "read_at":null,"source":"test","summary":"summary a","title":"title a","url":null}],\
        "nextExpiry":"2026-11-23T11:00:00.000000Z","unreadCount":1}
        """
        let snapshot = try ServerJSON.makeDecoder().decode(WidgetSnapshot.self, from: Data(json.utf8))
        #expect(snapshot.items.map(\.id) == ["a"])
        #expect(snapshot.unreadCount == 1)
        #expect(snapshot.nextExpiry == now.addingTimeInterval(3600))
        #expect(snapshot.latestVocab == nil)
    }

    @Test func latestVocabRoundTripsThroughJSON() throws {
        let snapshot = WidgetSnapshot.make(items: [vocab("v", createdSecondsAgo: 30)], pending: [], now: now)
        #expect(snapshot.latestVocab != nil)
        let data = try ServerJSON.makeEncoder().encode(snapshot)
        #expect(try ServerJSON.makeDecoder().decode(WidgetSnapshot.self, from: data) == snapshot)
    }

    // MARK: Widget kinds

    @Test func everyWidgetKindIsListedOnce() {
        #expect(WidgetKind.all == [WidgetKind.items, WidgetKind.vocab])
        #expect(Set(WidgetKind.all).count == WidgetKind.all.count)
    }
}

/// Timeline entries the widgets hand WidgetKit: one now, one at each expiry before the next palette
/// change, and one at the palette change.
extension WidgetSnapshotTests {
@Suite("Widget timeline")
struct Timeline {
    private let now = TestData.now

    /// `now` is 17:00 in Saigon, a slot start, so the next palette change is 20:00 (three hours later).
    private var saigon: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Saigon")!
        return calendar
    }

    private let threeHours: TimeInterval = 3 * 3600

    @Test func entriesNowAndAtTheNextPaletteChange() {
        let items = [TestData.item("a", expiresIn: nil)]
        let entries = WidgetTimeline.entries(items: items, pending: [], now: now, limit: 6, calendar: saigon)
        #expect(entries.map(\.date) == [now, now.addingTimeInterval(threeHours)])
        #expect(entries.map(\.palette) == entries.map { PaletteSchedule.palette(at: $0.date, calendar: saigon) })
        #expect(entries.allSatisfy { $0.snapshot.items.map(\.id) == ["a"] })
    }

    @Test func eachExpiryBeforeThePaletteChangeGetsItsOwnEntry() {
        let items = [
            TestData.item("soon", createdSecondsAgo: 10, expiresIn: 600),
            TestData.item("later", createdSecondsAgo: 20, expiresIn: 3600),
            TestData.item("after-change", createdSecondsAgo: 30, expiresIn: threeHours + 60),
        ]
        let entries = WidgetTimeline.entries(items: items, pending: [], now: now, limit: 6, calendar: saigon)
        #expect(entries.map(\.date) == [now, now.addingTimeInterval(600), now.addingTimeInterval(3600), now.addingTimeInterval(threeHours)])
        #expect(entries.map { $0.snapshot.items.map(\.id) } == [
            ["soon", "later", "after-change"],
            ["later", "after-change"],
            ["after-change"],
            ["after-change"],
        ])
        #expect(entries.map(\.snapshot.unreadCount) == [3, 2, 1, 1])
    }

    @Test func anExpiryAtThePaletteChangeSharesItsEntry() {
        let items = [TestData.item("a", expiresIn: threeHours)]
        let entries = WidgetTimeline.entries(items: items, pending: [], now: now, limit: 6, calendar: saigon)
        #expect(entries.map(\.date) == [now, now.addingTimeInterval(threeHours)])
        #expect(entries.last?.snapshot == .empty)
    }

    @Test func pendingActionsAndTheLimitApplyToEveryEntry() {
        let items = (0..<4).map { TestData.item("i\($0)", createdSecondsAgo: TimeInterval(10 * ($0 + 1)), expiresIn: nil) }
        let entries = WidgetTimeline.entries(
            items: items,
            pending: [WidgetAction(itemId: "i0", operation: .delete, createdAt: now)],
            now: now, limit: 2, calendar: saigon
        )
        #expect(entries.allSatisfy { $0.snapshot.items.map(\.id) == ["i1", "i2"] && $0.snapshot.unreadCount == 3 })
    }

    @Test func withoutAStoreTheTimelineStillChangesPaletteOnTime() {
        let dates = WidgetTimeline.paletteDates(now: now, calendar: saigon)
        #expect(dates.map(\.date) == [now, now.addingTimeInterval(threeHours)])
        #expect(dates.map(\.palette) == dates.map { PaletteSchedule.palette(at: $0.date, calendar: saigon) })
    }
}
}
