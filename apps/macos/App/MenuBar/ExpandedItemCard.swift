import AppKit
import OSWidgetKit
import SwiftUI

/// An item with its full content: an Aurora band with the source, time, kind and title, then
/// `ItemDetailContent`, then the actions.
///
/// The newest item shows a "Mới nhất" badge and cannot be collapsed; its content is capped in height and
/// fades into a "Xem tiếp trong cửa sổ lớn" button when it is taller. Every other expanded item has a
/// collapse button and shows all of its content.
struct ExpandedItemCard: View {
    /// The tallest the newest item's content gets before it is clipped.
    static let maxContentHeight: CGFloat = 320
    /// A double-click that lands this soon after a link opened belongs to the link.
    private static let linkWindow: TimeInterval = 0.5

    let item: Item
    let isNewest: Bool
    let isHighlighted: Bool
    let isFlashing: Bool
    let store: ItemStore
    let collapse: () -> Void
    /// Opens the larger window on this item. The card marks the item read before calling it.
    let openInWindow: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(ThemeClock.self) private var themeClock
    @AppStorage(AppConfig.translationLangKey, store: AppConfig.sharedDefaults)
    private var translationLang = VocabDisplay.systemSetting
    @State private var contentHeight: CGFloat = 0
    @State private var lastLinkOpenedAt: TimeInterval?

    private var stops: [PaletteColor] { themeClock.palette.stops(for: colorScheme) }
    private var ink: Color { Palette.ink(for: colorScheme).color }
    private var base: PaletteColor { Palette.base(for: colorScheme) }
    private var isClipped: Bool { isNewest && contentHeight > Self.maxContentHeight }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                band
                content
            }
            .contentShape(Rectangle())
            // A double-tap gesture would hold back every button in the band (collapse, pronounce) until
            // the double-click interval ran out, so a single tap reads the click count instead.
            .onTapGesture {
                guard NSApp.currentEvent?.clickCount == 2, !linkJustOpened else { return }
                openInWindow()
            }
            footer
        }
        .foregroundStyle(ink)
        .background(base.color.opacity(0.72))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(stops[2].color.opacity(0.85), lineWidth: 3)
                .opacity(isFlashing ? 1 : 0)
                .animation(.easeOut(duration: 1.2), value: isFlashing)
        }
        .shadow(color: .black.opacity(0.06), radius: 5, y: 1)
        .overlay {
            if isHighlighted {
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(stops[2].color.opacity(0.15))
                    .allowsHitTesting(false)
            }
        }
        .environment(\.openURL, OpenURLAction { url in
            guard URLPolicy.isOpenable(url) else { return .discarded }
            lastLinkOpenedAt = ProcessInfo.processInfo.systemUptime
            markRead()
            NSWorkspace.shared.open(url)
            return .handled
        })
        .accessibilityElement(children: .contain)
    }

    private var linkJustOpened: Bool {
        guard let lastLinkOpenedAt else { return false }
        return ProcessInfo.processInfo.systemUptime - lastLinkOpenedAt < Self.linkWindow
    }

    // MARK: - Band

    private var band: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(String(item.source.prefix(1)).uppercased())
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .frame(width: 26, height: 26)
                    .background(base.color.opacity(0.55), in: Circle())
                Text(item.source).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Text(ageSince: item.createdAt).font(.system(size: 13)).opacity(0.65).lineLimit(1).layoutPriority(1)
                badge(ItemKindLabel.text(for: item))
                if item.isRead { badge("Đã đọc") }
                Spacer(minLength: 0)
            }
            .padding(.trailing, 84)
            if case .vocab(let vocab) = item.content {
                let display = VocabDisplay.resolve(content: vocab, setting: translationLang)
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: vocab.word)
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .lineLimit(3)
                        .minimumScaleFactor(0.6)
                    if let gloss = display.gloss {
                        Text(verbatim: gloss)
                            .font(.system(size: 15, weight: .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(spacing: 8) {
                        iconButton("speaker.wave.2", label: "Phát âm") {
                            Pronouncer.shared.pronounce(word: vocab.word, audioURL: vocab.audioURL)
                        }
                        VocabPronunciation(display: display, size: 15)
                    }
                }
            } else {
                Text(item.title)
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { bandBackground }
        .overlay(alignment: .topTrailing) {
            if isNewest {
                // Same top inset and 26 pt height as the source row, so the centres line up with its chips.
                badge("Mới nhất").frame(height: 26).padding(.top, 12).padding(.trailing, 14)
            } else {
                iconButton("chevron.up", label: "Thu gọn", size: 26, action: collapse)
                    .padding(.top, 12).padding(.trailing, 14)
            }
        }
    }

    /// The Aurora gradient of the band: the first stop glows from the top left, the last from the bottom
    /// right, over a wash of the middle stop.
    private var bandBackground: some View {
        ZStack {
            stops[1].mixed(with: base, fraction: 0.6).color
            RadialGradient(colors: [stops[0].color, .clear], center: .topLeading, startRadius: 0, endRadius: 260)
            RadialGradient(colors: [stops[2].color, .clear], center: .bottomTrailing, startRadius: 0, endRadius: 280)
        }
    }

    private func badge(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11.5, weight: .semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(base.color.opacity(0.5), in: Capsule())
            .lineLimit(1)
            .fixedSize()
    }

    // MARK: - Content

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            ItemDetailContent(item: item, tint: stops[2].color)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
                .frame(height: isClipped ? Self.maxContentHeight : nil, alignment: .top)
                .clipped()
                .mask {
                    if isClipped {
                        LinearGradient(
                            stops: [.init(color: .black, location: 0.78), .init(color: .clear, location: 1)],
                            startPoint: .top, endPoint: .bottom
                        )
                    } else {
                        Color.black
                    }
                }
            if isClipped {
                Button {
                    openInWindow()
                } label: {
                    Label("Xem tiếp trong cửa sổ lớn", systemImage: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(ink.opacity(0.1), in: Capsule())
                }
                .buttonStyle(.plain)
                .padding(.top, 6)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 4)
    }

    // MARK: - Footer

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
            iconButton("arrow.up.left.and.arrow.down.right", label: "Mở cửa sổ lớn", action: openInWindow)
            iconButton("trash", label: "Xoá") { store.delete(item.id) }
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    /// "Đã thuộc" until pressed, then the mark's state.
    @ViewBuilder private var knownControl: some View {
        if let state = store.knownState(of: item.id) {
            Text(state.label)
                .font(.system(size: 12, weight: .semibold))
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
                .font(.system(size: 12, weight: .semibold))
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .foregroundStyle(prominent ? base.color : ink)
                .background(prominent ? ink : ink.opacity(0.12), in: Capsule())
                .lineLimit(1)
                .fixedSize()
        }
        .buttonStyle(.plain)
    }

    private func iconButton(
        _ symbol: String, label: String, size: CGFloat = 30, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .frame(width: size, height: size)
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
