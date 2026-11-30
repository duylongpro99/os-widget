import AppKit
import OSWidgetKit
import SwiftUI

/// What the list under the icon remembers while it is open: which items are expanded, the items that
/// arrived while it was open (shown with an accent background for a few seconds), and the item a deep
/// link asked for (scrolled to and flashed). Closing the list clears all of it.
@MainActor
@Observable
final class ItemListModel {
    static let highlightDuration: Duration = .seconds(4)
    static let flashDuration: Duration = .seconds(1.6)

    /// A request to scroll to an item; `serial` makes asking for the same item twice a new request.
    struct ScrollRequest: Equatable {
        let id: String
        let serial: Int
    }

    private(set) var highlighted: Set<String> = []
    private(set) var expansion = ListExpansion()
    private(set) var flashing: String?
    private(set) var scrollRequest: ScrollRequest?
    @ObservationIgnored private var clearTasks: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var flashTask: Task<Void, Never>?
    @ObservationIgnored private var scrollSerial = 0

    func highlight(_ ids: [String]) {
        for id in ids {
            highlighted.insert(id)
            clearTasks[id]?.cancel()
            clearTasks[id] = Task { [weak self] in
                try? await Task.sleep(for: Self.highlightDuration)
                guard !Task.isCancelled else { return }
                self?.highlighted.remove(id)
                self?.clearTasks[id] = nil
            }
        }
    }

    func isExpanded(_ id: String, in visibleIDs: [String]) -> Bool {
        expansion.isExpanded(id, in: visibleIDs)
    }

    func toggle(_ id: String, in visibleIDs: [String]) -> ListExpansion.Change {
        expansion.toggle(id, in: visibleIDs)
    }

    /// Expands the item, scrolls to it and flashes its border. Does nothing for an id that is not listed.
    func focus(_ id: String, in visibleIDs: [String]) -> ListExpansion.Change {
        guard visibleIDs.contains(id) else { return .none }
        let change = expansion.focus(id, in: visibleIDs)
        scrollSerial += 1
        scrollRequest = ScrollRequest(id: id, serial: scrollSerial)
        flashing = id
        flashTask?.cancel()
        flashTask = Task { [weak self] in
            try? await Task.sleep(for: Self.flashDuration)
            guard !Task.isCancelled else { return }
            self?.flashing = nil
        }
        return change
    }

    func reconcile(with visibleIDs: [String]) {
        expansion.reconcile(with: visibleIDs)
    }

    func clear() {
        clearTasks.values.forEach { $0.cancel() }
        clearTasks = [:]
        flashTask?.cancel()
        flashTask = nil
        highlighted = []
        expansion.clear()
        flashing = nil
        scrollRequest = nil
    }
}

/// The item list in the menu bar popover: a header, then the newest item fully expanded and every other
/// item as one line that expands in place. Every action goes through the store; the sync engine sends the
/// queued action.
///
/// Expanding a collapsed row, opening an item's link and opening it in the larger window mark it read.
/// The newest item stays unread until the user marks it or opens its link, and collapsing never changes
/// the read state.
struct ItemListView: View {
    static let width: CGFloat = 410
    static let maxHeight: CGFloat = 600

    let store: ItemStore
    let model: ItemListModel
    let syncStatus: SyncStatusModel
    let openSettings: () -> Void
    /// Opens the larger window on an item.
    let openDetail: (String) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(ThemeClock.self) private var themeClock
    @State private var listHeight: CGFloat = 0
    @State private var chromeHeight: CGFloat = 0

    var body: some View {
        let items = store.visibleItems
        let ids = items.map(\.id)
        let ink = Palette.ink(for: colorScheme).color
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                header
                divider
                if let status = syncStatus.status, let message = status.message(now: Date()) {
                    SyncStatusBanner(status: status, message: message, openSettings: openSettings)
                    divider
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { chromeHeight = $0 }
            if items.isEmpty {
                Text("Chưa có mục nào")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 32)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 6) {
                            ForEach(items) { item in
                                row(for: item, ids: ids)
                                    .id(item.id)
                            }
                        }
                        .padding(8)
                        .animation(.default, value: ids)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { listHeight = $0 }
                    }
                    .frame(height: min(max(listHeight, 1), Self.maxHeight - chromeHeight))
                    .task(id: model.scrollRequest) {
                        guard let request = model.scrollRequest else { return }
                        // Let the newly expanded card lay out before measuring where to scroll.
                        try? await Task.sleep(for: .milliseconds(60))
                        withAnimation(.easeInOut(duration: 0.35)) {
                            proxy.scrollTo(request.id, anchor: .top)
                        }
                    }
                }
            }
        }
        .frame(width: Self.width)
        .foregroundStyle(ink)
        .background { surface }
        .onChange(of: ids) { _, ids in model.reconcile(with: ids) }
    }

    @ViewBuilder
    private func row(for item: Item, ids: [String]) -> some View {
        if model.isExpanded(item.id, in: ids) {
            ExpandedItemCard(
                item: item,
                isNewest: item.id == ids.first,
                isHighlighted: model.highlighted.contains(item.id),
                isFlashing: model.flashing == item.id,
                store: store,
                collapse: { _ = model.toggle(item.id, in: ids) },
                openInWindow: { openInWindow(item) }
            )
        } else {
            CollapsedItemRow(
                item: item,
                isHighlighted: model.highlighted.contains(item.id),
                expand: {
                    if model.toggle(item.id, in: ids).marksRead, !item.isRead {
                        store.markRead(item.id)
                    }
                }
            )
        }
    }

    /// Opening an item in the larger window marks it read.
    private func openInWindow(_ item: Item) {
        if !item.isRead { store.markRead(item.id) }
        openDetail(item.id)
    }

    /// The popover's own material shows through; this adds the palette's tint and the neutral base.
    private var surface: some View {
        ZStack {
            Palette.base(for: colorScheme).color.opacity(0.86)
            AuroraBackground(palette: themeClock.palette).opacity(0.22)
        }
    }

    private var divider: some View {
        Rectangle().fill(Palette.ink(for: colorScheme).color.opacity(0.09)).frame(height: 1)
    }

    private var header: some View {
        HStack(spacing: 8) {
            PeekShape(pose: store.unreadCount > 0 ? .unread : .idle, faceStyle: .gradient(themeClock.palette))
                .frame(width: 26, height: 26)
            Text("What's up")
                .font(.system(size: 15, weight: .bold, design: .rounded))
            Spacer()
            let unread = store.unreadCount
            if unread > 0 {
                Text("\(unread) chưa đọc").font(.system(size: 12)).opacity(0.65)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }
}

/// The sync status under the list header when it is not ok.
private struct SyncStatusBanner: View {
    let status: SyncStatus
    let message: String
    let openSettings: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .foregroundStyle(status.isWarning ? Color.orange : Color.secondary)
                .accessibilityHidden(true)
            Text(message)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if status.needsSettings {
                Button("Mở Cài đặt…", action: openSettings)
                    .buttonStyle(.link)
                    .font(.caption)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(status.isWarning ? Color.orange.opacity(0.12) : Color.secondary.opacity(0.08))
    }

    private var symbol: String {
        switch status {
        case .offline: "wifi.slash"
        case .notConfigured: "gearshape"
        case .ok, .serverUnreachable, .authFailed: "exclamationmark.triangle.fill"
        }
    }
}
