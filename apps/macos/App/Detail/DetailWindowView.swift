import AppKit
import OSWidgetKit
import SwiftUI

/// What the window shows: the selected item, kept by `DetailSelection`. Showing an item marks it read, but
/// only when it is unread, because `ItemStore.markRead` does not skip an item that is already read.
@MainActor
@Observable
final class DetailWindowModel {
    private let store: ItemStore
    private(set) var selection = DetailSelection()

    init(store: ItemStore) {
        self.store = store
    }

    var selectedID: String? { selection.selectedID }

    func show(_ id: String) {
        markRead(selection.show(id, in: ids))
    }

    func step(_ direction: DetailSelection.Direction) {
        markRead(selection.step(direction, in: ids))
    }

    func canStep(_ direction: DetailSelection.Direction) -> Bool {
        selection.canStep(direction, in: ids)
    }

    /// Follows the list: when the shown item is deleted or expires, its neighbour is shown.
    func reconcile() {
        markRead(selection.reconcile(with: ids))
    }

    func clear() {
        selection.clear()
    }

    private var ids: [String] { store.visibleItems.map(\.id) }

    private func markRead(_ id: String?) {
        if let id, store.item(id: id)?.isRead == false {
            store.markRead(id)
        }
    }
}

/// The window's content: the items in a sidebar, unread ones bold, and the selected one in full beside
/// it under an Aurora band, with the same actions as the list.
struct DetailWindowView: View {
    static let sidebarWidth: CGFloat = 250

    let store: ItemStore
    let model: DetailWindowModel
    let close: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(ThemeClock.self) private var themeClock

    var body: some View {
        let items = store.visibleItems
        let selected = items.first { $0.id == model.selectedID }
        NavigationSplitView {
            Sidebar(items: items, selectedID: model.selectedID, select: model.show)
                .navigationSplitViewColumnWidth(min: 200, ideal: Self.sidebarWidth, max: 340)
        } detail: {
            Group {
                if let selected {
                    DetailPane(item: selected, store: store)
                        .id(selected.id)
                } else {
                    EmptyDetail()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .foregroundStyle(Palette.ink(for: colorScheme).color)
        .background { surface }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button { model.step(.previous) } label: { Label("Tin trước", systemImage: "chevron.up") }
                    .keyboardShortcut(.upArrow, modifiers: [])
                    .disabled(!model.canStep(.previous))
                    .help("Tin trước")
                Button { model.step(.next) } label: { Label("Tin sau", systemImage: "chevron.down") }
                    .keyboardShortcut(.downArrow, modifiers: [])
                    .disabled(!model.canStep(.next))
                    .help("Tin sau")
            }
        }
        .onChange(of: items.map(\.id)) { model.reconcile() }
    }

    private var surface: some View {
        ZStack {
            Palette.base(for: colorScheme).color
            AuroraBackground(palette: themeClock.palette).opacity(0.22)
        }
        .ignoresSafeArea()
    }
}

/// Every visible item as two lines: title, then source and age.
private struct Sidebar: View {
    let items: [Item]
    let selectedID: String?
    let select: (String) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(ThemeClock.self) private var themeClock

    var body: some View {
        let stops = themeClock.palette.stops(for: colorScheme)
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(items) { item in
                        Button { select(item.id) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.system(size: 14, weight: item.isRead ? .regular : .semibold))
                                    .lineLimit(1)
                                HStack(spacing: 4) {
                                    Text(item.source).lineLimit(1)
                                    Text(verbatim: "·")
                                    Text(ageSince: item.createdAt).lineLimit(1)
                                }
                                .font(.system(size: 12))
                                .opacity(0.65)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                item.id == selectedID ? stops[1].color.opacity(0.45) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(item.id == selectedID ? .isSelected : [])
                    }
                }
                .padding(8)
            }
            // Stepping with the arrows or the toolbar keeps the shown item in sight.
            .onChange(of: selectedID) { _, id in
                guard let id else { return }
                withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(id) }
            }
        }
    }
}

private struct EmptyDetail: View {
    var body: some View {
        VStack(spacing: 14) {
            SparrowShape(pose: .idle)
                .frame(width: 64, height: 64)
            Text("Chưa có mục nào")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
            Text("Tin mới sẽ hiện ở đây.")
                .foregroundStyle(.secondary)
        }
    }
}

/// One item in full: the Aurora band with the source, time, kind and title, then the content at a larger
/// size, then the actions.
private struct DetailPane: View {
    static let textScale: CGFloat = 16.0 / 14.0
    static let contentMaxWidth: CGFloat = 720

    let item: Item
    let store: ItemStore

    @Environment(\.colorScheme) private var colorScheme
    @Environment(ThemeClock.self) private var themeClock
    @AppStorage(AppConfig.translationLangKey, store: AppConfig.sharedDefaults)
    private var translationLang = VocabDisplay.systemSetting

    private var stops: [PaletteColor] { themeClock.palette.stops(for: colorScheme) }
    private var ink: Color { Palette.ink(for: colorScheme).color }
    private var base: PaletteColor { Palette.base(for: colorScheme) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                band
                ItemDetailContent(item: item, tint: stops[2].color, textScale: Self.textScale)
                    .lineSpacing(4)
                    .frame(maxWidth: Self.contentMaxWidth, alignment: .leading)
                    .padding(.horizontal, 30)
                    .padding(.top, 22)
                    .padding(.bottom, 8)
                footer
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .environment(\.openURL, OpenURLAction { url in
            guard URLPolicy.isOpenable(url) else { return .discarded }
            markRead()
            NSWorkspace.shared.open(url)
            return .handled
        })
    }

    private var band: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(String(item.source.prefix(1)).uppercased())
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .frame(width: 28, height: 28)
                    .background(base.color.opacity(0.55), in: Circle())
                Text(item.source).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                Text(ageSince: item.createdAt).font(.system(size: 14)).opacity(0.65).lineLimit(1)
                badge(ItemKindLabel.text(for: item))
                if item.isRead { badge("Đã đọc") }
            }
            if case .vocab(let vocab) = item.content {
                let display = VocabDisplay.resolve(content: vocab, setting: translationLang)
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: vocab.word)
                        .font(.system(size: 52, weight: .bold, design: .rounded))
                        // A phrase or idiom can run long: shrink a little, then cut after four lines.
                        .lineLimit(4)
                        .minimumScaleFactor(0.5)
                        .fixedSize(horizontal: false, vertical: true)
                    if let gloss = display.gloss {
                        Text(verbatim: gloss)
                            .font(.system(size: 19, weight: .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(spacing: 8) {
                        iconButton("speaker.wave.2", label: "Phát âm") {
                            Pronouncer.shared.pronounce(word: vocab.word, audioURL: vocab.audioURL)
                        }
                        VocabPronunciation(display: display, size: 17)
                    }
                }
            } else {
                Text(item.title)
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 30)
        .padding(.top, 24)
        .padding(.bottom, 28)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { bandBackground }
    }

    /// The first stop glows from the top left, the last from the bottom right, over a wash of the middle.
    private var bandBackground: some View {
        ZStack {
            stops[1].mixed(with: base, fraction: 0.6).color
            RadialGradient(colors: [stops[0].color, .clear], center: .topLeading, startRadius: 0, endRadius: 420)
            RadialGradient(colors: [stops[2].color, .clear], center: .bottomTrailing, startRadius: 0, endRadius: 460)
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            if item.isRead {
                pill("Đánh dấu chưa đọc", prominent: false) { store.markUnread(item.id) }
            } else {
                pill("Đánh dấu đã đọc", prominent: true) { store.markRead(item.id) }
            }
            if item.canBeMarkedKnown {
                knownControl
            }
            if let url = URLPolicy.openableURL(item.url) {
                pill("Mở liên kết ↗", prominent: false) {
                    markRead()
                    NSWorkspace.shared.open(url)
                }
            }
            Spacer(minLength: 0)
            iconButton("trash", label: "Xoá") { store.delete(item.id) }
        }
        .padding(.horizontal, 30)
        .padding(.top, 12)
        .padding(.bottom, 18)
    }

    private func badge(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12.5, weight: .semibold))
            .padding(.horizontal, 9)
            .padding(.vertical, 2)
            .background(base.color.opacity(0.5), in: Capsule())
            .lineLimit(1)
            .fixedSize()
    }

    /// "Đã thuộc" until pressed, then the mark's state.
    @ViewBuilder private var knownControl: some View {
        if let state = store.knownState(of: item.id) {
            Text(state.label)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(state == .failed ? Color.red : ink.opacity(0.75))
                .lineLimit(1)
                .fixedSize()
        } else {
            pill("Đã thuộc", prominent: false) { store.markKnown(item.id) }
        }
    }

    private func pill(_ title: String, prominent: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .padding(.horizontal, 13)
                .padding(.vertical, 6)
                .foregroundStyle(prominent ? base.color : ink)
                .background(prominent ? ink : ink.opacity(0.12), in: Capsule())
                .lineLimit(1)
                .fixedSize()
        }
        .buttonStyle(.plain)
    }

    private func iconButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .frame(width: 32, height: 32)
                .background(ink.opacity(0.1), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .help(label)
    }

    private func markRead() {
        if !item.isRead { store.markRead(item.id) }
    }
}
