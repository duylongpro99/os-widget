import OSWidgetKit
import SwiftUI
import WidgetKit

/// The items widget on the Aurora background.
///
/// - Small: the unread count, the newest title and Peek rising from the bottom edge.
/// - Medium: the newest item large, with "Đã đọc" and "Xem chi tiết".
/// - Large: the same, then the next four items in frosted rows.
struct ItemsWidgetView: View {
    let entry: ItemsEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        ItemsWidgetContent(entry: entry, size: WidgetSize(family: family))
    }
}

/// The items widget at one size, apart from WidgetKit's family so it can be drawn at any size.
struct ItemsWidgetContent: View {
    let entry: ItemsEntry
    let size: WidgetSize

    var body: some View {
        Group {
            switch size {
            case .small: small
            case .medium: wide(rows: 0)
            case .large: wide(rows: 4)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .auroraWidget(palette: entry.palette)
    }

    private var unread: Int { entry.snapshot?.unreadCount ?? 0 }

    // MARK: Small

    private var small: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: "What's up")
                .font(.system(size: 14, weight: .bold, design: .rounded))
            if let snapshot = entry.snapshot {
                Text(unread, format: .number)
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .widgetAccentable()
                Text("tin mới đang chờ")
                    .font(.system(size: 12))
                    .opacity(0.8)
                if let newest = snapshot.items.first {
                    Text(verbatim: newest.title)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(2)
                        .frame(maxWidth: 96, alignment: .leading)
                } else {
                    Text("Chưa có mục")
                        .font(.system(size: 13))
                        .opacity(0.8)
                }
            } else {
                Spacer(minLength: 0)
                Text("Mở What's up để đồng bộ")
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(3)
                    .frame(maxWidth: 96, alignment: .leading)
            }
        }
        .padding(AuroraMetrics.padding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(entry.snapshot?.items.first.map { DeepLink.url(forItem: $0.id) })
        .overlay(alignment: .bottomTrailing) {
            PeekShape(pose: PeekMood.pose(for: entry.snapshot))
                .frame(width: 92, height: 92)
                .offset(x: 8, y: 16)
                .widgetAccentable()
        }
    }

    // MARK: Medium and large

    private func wide(rows: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            AuroraHeader(title: "What's up", pose: PeekMood.pose(for: entry.snapshot)) {
                if unread > 0 {
                    CountPill(text: Text("\(unread) mới"))
                }
            }
            if let snapshot = entry.snapshot {
                if let newest = snapshot.items.first {
                    Link(destination: DeepLink.url(forItem: newest.id)) {
                        HeroItem(item: newest, titleLines: rows == 0 ? 1 : 2)
                    }
                    HeroButtons(item: newest)
                    if rows > 0 {
                        VStack(spacing: 6) {
                            ForEach(snapshot.items.dropFirst().prefix(rows)) { item in
                                ItemRow(item: item)
                            }
                        }
                        .padding(.top, 4)
                    }
                    Spacer(minLength: 0)
                } else {
                    AuroraMessage(text: "Chưa có mục")
                }
            } else {
                AuroraMessage(text: "Mở What's up để đồng bộ")
            }
        }
        .padding(AuroraMetrics.padding)
    }
}

/// The newest item: source and time, the title large and one detail line.
private struct HeroItem: View {
    let item: Item
    let titleLines: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 3) {
                Text(verbatim: item.source)
                Text(verbatim: "·")
                Text(ageSince: item.createdAt)
            }
            .font(.system(size: 11.5, weight: .semibold))
            .opacity(0.75)
            .lineLimit(1)
            Text(verbatim: item.title)
                .font(.system(size: 21, weight: item.isRead ? .semibold : .bold, design: .rounded))
                .lineLimit(titleLines)
                .minimumScaleFactor(0.8)
            if let detail = CompactCardView.detail(for: item) {
                Text(verbatim: detail)
                    .font(.system(size: 13))
                    .opacity(0.8)
                    .lineLimit(titleLines == 1 ? 1 : 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// "Đã đọc" while the newest item is unread, "Xem chi tiết", and a delete button at the end.
private struct HeroButtons: View {
    let item: Item
    @Environment(\.auroraInk) private var ink

    var body: some View {
        HStack(spacing: 6) {
            if !item.isRead {
                Button(intent: MarkItemReadIntent(itemID: item.id)) {
                    Text("Đã đọc").pill(fill: ink.strongFill, text: ink.onStrongFill)
                }
            }
            Link(destination: DeepLink.url(forItem: item.id)) {
                Text("Xem chi tiết").pill(fill: ink.softFill, text: ink.text)
            }
            Spacer(minLength: 0)
            Button(intent: DeleteItemIntent(itemID: item.id)) {
                Image(systemName: "trash")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 26, height: 26)
                    .background(ink.softFill, in: .circle)
            }
            .accessibilityLabel(Text("Xoá"))
        }
        .buttonStyle(.plain)
    }
}

// MARK: Shared Aurora pieces

enum AuroraMetrics {
    static let padding: CGFloat = 14
}

/// Peek's pose for what the widget shows: happy while something is unread, resting when everything is
/// read, dozing when there is nothing, and under the dashed arc when the store cannot be read.
enum PeekMood {
    static func pose(for snapshot: WidgetSnapshot?) -> PeekShape.Pose {
        guard let snapshot else { return .offline }
        if snapshot.unreadCount > 0 { return .unread }
        return snapshot.items.isEmpty && snapshot.latestVocab == nil ? .quiet : .idle
    }
}

/// The colours text and controls use. On the gradient they follow the palette's ink; in the dimmed and
/// accented modes the system tints the content, so they fall back to the primary colour, which it
/// keeps readable on its own background.
struct AuroraInk {
    let text: Color
    let softFill: Color
    let strongFill: Color
    let onStrongFill: Color
    let rowFill: Color

    init(colorScheme: ColorScheme, renderingMode: WidgetRenderingMode) {
        if renderingMode == .fullColor {
            let ink = Palette.ink(for: colorScheme).color
            text = ink
            softFill = ink.opacity(0.12)
            strongFill = ink
            onStrongFill = Palette.base(for: colorScheme).color
            rowFill = Palette.base(for: colorScheme).color.opacity(0.38)
        } else {
            text = .primary
            softFill = Color.primary.opacity(0.12)
            strongFill = Color.primary.opacity(0.12)
            onStrongFill = .primary
            rowFill = Color.primary.opacity(0.08)
        }
    }
}

extension EnvironmentValues {
    @Entry var auroraInk = AuroraInk(colorScheme: .light, renderingMode: .fullColor)
}

private struct AuroraWidget: ViewModifier {
    let palette: Palette
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetRenderingMode) private var renderingMode

    func body(content: Content) -> some View {
        let ink = AuroraInk(colorScheme: colorScheme, renderingMode: renderingMode)
        content
            .foregroundStyle(ink.text)
            .environment(\.auroraInk, ink)
            .containerBackground(for: .widget) {
                AuroraBackground(palette: palette)
            }
    }
}

extension View {
    /// Draws the widget on the palette's Aurora gradient with the palette's ink.
    func auroraWidget(palette: Palette) -> some View {
        modifier(AuroraWidget(palette: palette))
    }

    fileprivate func pill(fill: Color, text: Color) -> some View {
        font(.system(size: 12, weight: .semibold))
            .foregroundStyle(text)
            .lineLimit(1)
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(fill, in: .capsule)
    }
}

/// Peek, the title and a trailing pill.
struct AuroraHeader<Trailing: View>: View {
    let title: LocalizedStringKey
    let pose: PeekShape.Pose
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: 7) {
            PeekShape(pose: pose)
                .frame(width: 22, height: 22)
                .widgetAccentable()
            Text(title)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .lineLimit(1)
            Spacer(minLength: 4)
            trailing
        }
    }
}

/// The small rounded label at the end of a header.
struct CountPill: View {
    let text: Text
    @Environment(\.auroraInk) private var ink

    var body: some View {
        text
            .font(.system(size: 11.5, weight: .semibold))
            .monospacedDigit()
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(ink.softFill, in: .capsule)
            .widgetAccentable()
    }
}

/// A centred message for the empty and not-yet-synced states.
struct AuroraMessage: View {
    let text: LocalizedStringKey

    var body: some View {
        Text(text)
            .font(.callout)
            .multilineTextAlignment(.center)
            .opacity(0.75)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
