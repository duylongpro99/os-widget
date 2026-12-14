import Foundation
import OSWidgetKit
import os
import WidgetKit

/// What a widget draws from one point in time.
struct ItemsEntry: TimelineEntry {
    let date: Date
    /// `nil` when the shared store cannot be read: no App Group, no store yet, or an unreadable file.
    let snapshot: WidgetSnapshot?
    /// The palette of the slot `date` falls in.
    let palette: Palette

    init(date: Date, snapshot: WidgetSnapshot?, palette: Palette? = nil) {
        self.date = date
        self.snapshot = snapshot
        self.palette = palette ?? PaletteSchedule.palette(at: date)
    }
}

/// Reads the store the app keeps in the App Group container, lays the actions still waiting in the
/// inbox over it, and hands WidgetKit a timeline. It never writes anything.
///
/// The timeline has an entry now, one at each item expiry before the next palette change and one at
/// that change; WidgetKit asks for a new timeline after the last one. So the colour follows the slot
/// and expired items drop out without the app asking for a reload.
struct ItemsProvider: TimelineProvider {
    /// What the widget shows, which decides how many items its snapshot keeps.
    enum Content: String {
        case items
        case vocab

        func limit(for size: WidgetSize) -> Int {
            switch self {
            case .items: size.rowLimit
            // The vocab widget reads only `latestVocab`, which is kept whatever the limit.
            case .vocab: 0
            }
        }
    }

    private static let log = Logger(subsystem: "local.oswidget.app", category: "widget")

    let content: Content

    func placeholder(in context: Context) -> ItemsEntry {
        ItemsEntry(date: Date(), snapshot: ItemsSamples.snapshot)
    }

    func getSnapshot(in context: Context, completion: @escaping (ItemsEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
        } else {
            completion(entries(size: WidgetSize(family: context.family), now: Date())[0])
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ItemsEntry>) -> Void) {
        let size = WidgetSize(family: context.family)
        let entries = entries(size: size, now: Date())
        let first = entries[0].snapshot
        let shown = first?.items ?? []
        Self.log.notice("widget.timeline family=\(size.rawValue, privacy: .public) items=\(shown.count, privacy: .public) unread=\(first?.unreadCount ?? 0, privacy: .public) top=\(shown.first?.id ?? "none", privacy: .public) widget=\(content.rawValue, privacy: .public) entries=\(entries.count, privacy: .public)")
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    /// The entries for `size` built from the shared store and the inbox, first one at `now`.
    private func entries(size: WidgetSize, now: Date) -> [ItemsEntry] {
        guard let location = Self.storeLocation(), let contents = StoreReader.read(location: location) else {
            return WidgetTimeline.paletteDates(now: now).map {
                ItemsEntry(date: $0.date, snapshot: nil, palette: $0.palette)
            }
        }
        return WidgetTimeline.entries(
            items: contents.items,
            pending: ActionInbox(location: location).pending(),
            now: now,
            limit: content.limit(for: size),
            translationLang: AppConfig().translationLang
        ).map { ItemsEntry(date: $0.date, snapshot: $0.snapshot, palette: $0.palette) }
    }

    private static func storeLocation() -> StoreLocation? {
        do {
            return try StoreLocation.appGroup()
        } catch {
            log.error("widget.store_unavailable error=\(String(describing: error), privacy: .public)")
            return nil
        }
    }
}

/// Fixed items for the widget gallery, placeholders and previews, so none of them reads a file.
enum ItemsSamples {
    static let vocab = Item(
        id: "sample-vocab", kind: "vocab", source: "Từ vựng",
        title: "serendipity", summary: "Sự tình cờ may mắn tìm ra điều hay.",
        body: .object([
            "word": .string("serendipity"),
            "ipa": .string("/ˌser.ənˈdɪp.ə.ti/"),
            "pos": .string("noun"),
            "meanings": .array([
                .object(["definition": .string("Sự tình cờ may mắn tìm ra điều hay mà mình không định tìm.")]),
            ]),
        ]),
        createdAt: Date().addingTimeInterval(-43 * 60)
    )

    static let items: [Item] = {
        let now = Date()
        return [
            Item(
                id: "sample-notification", kind: "notification", source: "Deploy bot",
                title: "Deploy xong bản 0.3 lên production",
                summary: "Worker đã lên bản mới, mọi kiểm tra đều xanh.",
                body: .object(["text": .string("Worker đã lên bản mới, mọi kiểm tra đều xanh.")]),
                createdAt: now.addingTimeInterval(-5 * 60)
            ),
            vocab,
            Item(
                id: "sample-generic", kind: "generic", source: "Báo cáo tuần",
                title: "Báo cáo tuần", summary: "Tóm tắt số liệu",
                body: .object(["blocks": .array([
                    .object(["type": .string("heading"), "text": .string("Tuần này ổn định")]),
                ])]),
                createdAt: now.addingTimeInterval(-2 * 3600)
            ),
            Item(
                id: "sample-backup", kind: "notification", source: "Sao lưu",
                title: "Sao lưu cơ sở dữ liệu xong", summary: "214 MB trong 41 giây",
                createdAt: now.addingTimeInterval(-5 * 3600), readAt: now.addingTimeInterval(-4 * 3600)
            ),
            Item(
                id: "sample-reminder", kind: "notification", source: "Nhắc việc",
                title: "Gia hạn tên miền trước thứ Sáu", summary: "Còn 4 ngày",
                createdAt: now.addingTimeInterval(-26 * 3600), readAt: now.addingTimeInterval(-20 * 3600)
            ),
        ]
    }()

    static let snapshot = WidgetSnapshot(items: items, unreadCount: 3, nextExpiry: nil, latestVocab: vocab)

    /// Every item read: no count, a resting Sẻ.
    static let allRead: WidgetSnapshot = {
        let read = items.map { item -> Item in
            var item = item
            item.readAt = item.readAt ?? Date()
            return item
        }
        return WidgetSnapshot(items: read, unreadCount: 0, nextExpiry: nil, latestVocab: read[1])
    }()
}
