import OSWidgetKit
import SwiftUI

/// One older item in the large widget: a frosted row with the unread dot, the title, the kind and age,
/// and the row's read and delete buttons at the end. Tapping the row opens the item in the app; the
/// buttons sit beside that link, not inside it, so they act on their own.
struct ItemRow: View {
    let item: Item
    @Environment(\.auroraInk) private var ink

    var body: some View {
        HStack(spacing: 8) {
            Link(destination: DeepLink.url(forItem: item.id)) {
                HStack(spacing: 8) {
                    UnreadDot(isRead: item.isRead)
                    Text(verbatim: item.title)
                        .font(.system(size: 13, weight: item.isRead ? .regular : .semibold))
                        .opacity(item.isRead ? 0.75 : 1)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: 3) {
                        Self.kindLabel(for: item)
                        Text(verbatim: "·")
                        // A fixed width: the system renderer measures the live age text's ideal
                        // width as NaN, which left the whole large widget blank.
                        Text(ageSince: item.createdAt)
                            .frame(width: Self.ageWidth, alignment: .leading)
                    }
                    .font(.system(size: 11))
                    .opacity(0.6)
                    .lineLimit(1)
                    .fixedSize()
                }
            }
            ItemRowActions(item: item)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(ink.rowFill, in: .rect(cornerRadius: 12))
    }

    /// Room for the longest age the row can show, "59 seconds" at 11 pt.
    static let ageWidth: CGFloat = 62

    /// The kind as the user reads it; an unknown kind shows its source instead.
    static func kindLabel(for item: Item) -> Text {
        switch item.kind {
        case "notification": Text("Thông báo")
        case "vocab": Text("Từ vựng")
        case "generic": Text("Báo cáo")
        default: Text(verbatim: item.source)
        }
    }
}

/// A filled dot for an unread item, an outline for a read one.
private struct UnreadDot: View {
    let isRead: Bool

    var body: some View {
        Group {
            if isRead {
                Circle().strokeBorder(lineWidth: 1).opacity(0.55)
            } else {
                Circle().fill()
            }
        }
        .frame(width: 7, height: 7)
        .widgetAccentable()
        .accessibilityLabel(isRead ? Text("Đã đọc") : Text("Chưa đọc"))
    }
}
