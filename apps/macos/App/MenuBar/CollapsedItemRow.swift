import AppKit
import OSWidgetKit
import SwiftUI

/// What the list says about an item's kind.
enum ItemKindLabel {
    static func text(for item: Item) -> String {
        switch item.content {
        case .notification: "Thông báo"
        case .generic: "Báo cáo"
        case .vocab: "Từ vựng"
        case .unknown: "Khác"
        }
    }
}

/// One line of the list: unread dot, title, then source, kind and age. A click expands it in place.
struct CollapsedItemRow: View {
    let item: Item
    let isHighlighted: Bool
    let expand: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(ThemeClock.self) private var themeClock

    var body: some View {
        let ink = Palette.ink(for: colorScheme).color
        let accent = themeClock.palette.stops(for: colorScheme)[2].color
        Button(action: expand) {
            HStack(spacing: 10) {
                Circle()
                    .fill(item.isRead ? Color.clear : accent.mixedWithInk(ink, fraction: 0.7))
                    .overlay {
                        if item.isRead {
                            Circle().strokeBorder(ink.opacity(0.4), lineWidth: 1)
                        }
                    }
                    .frame(width: 8, height: 8)
                    .accessibilityLabel(item.isRead ? "" : "Chưa đọc")
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.title)
                        .font(.system(size: 14, weight: item.isRead ? .regular : .semibold))
                        .opacity(item.isRead ? 0.75 : 1)
                        .lineLimit(1)
                    HStack(spacing: 3) {
                        Text(item.source)
                        Text("·")
                        Text(ItemKindLabel.text(for: item))
                        Text("·")
                        Text(ageSince: item.createdAt)
                    }
                    .font(.system(size: 12))
                    .opacity(0.6)
                    .lineLimit(1)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .opacity(0.5)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(ink)
        .background(isHighlighted ? accent.opacity(0.3) : ink.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .animation(.easeOut(duration: 0.6), value: isHighlighted)
        .accessibilityHint("Mở rộng")
    }
}

extension Color {
    /// Mixes two colours through `NSColor`, so a dot can lean towards the text colour.
    func mixedWithInk(_ ink: Color, fraction: Double) -> Color {
        Color(nsColor: (NSColor(self).blended(withFraction: 1 - fraction, of: NSColor(ink)) ?? NSColor(self)))
    }
}
