import OSWidgetKit
import SwiftUI
import WidgetKit

/// The vocab widget: the latest vocab item's word, IPA, part of speech and first meaning. It has no
/// pronounce control; the widget never plays sound.
struct VocabWidgetView: View {
    let entry: ItemsEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VocabWidgetContent(entry: entry, size: WidgetSize(family: family))
    }
}

/// The vocab widget at one size, apart from WidgetKit's family so it can be drawn at any size.
struct VocabWidgetContent: View {
    let entry: ItemsEntry
    let size: WidgetSize
    @AppStorage(VocabLanguage.defaultsKey, store: VocabLanguage.defaults)
    private var chosenLanguage: VocabLanguage = .default

    var body: some View {
        let isSmall = size == .small
        VStack(alignment: .leading, spacing: isSmall ? 4 : 8) {
            AuroraHeader(title: "Từ của giờ này", pose: SparrowMood.vocabPose(for: entry.snapshot)) {
                if !isSmall, let vocab = vocab, let tag = vocab.content.localized(to: chosenLanguage).tag {
                    CountPill(text: Text(verbatim: tag))
                }
            }
            if let vocab {
                VocabBody(vocab: vocab.content, isRead: vocab.item.isRead, isSmall: isSmall)
            } else if entry.snapshot == nil {
                AuroraMessage(text: "Mở What's up để đồng bộ")
            } else {
                AuroraMessage(text: "Chưa có từ nào")
            }
        }
        .padding(AuroraMetrics.padding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(vocab.map { DeepLink.url(forItem: $0.item.id) })
        .auroraWidget(palette: entry.palette)
    }

    /// The latest vocab item with its decoded body. The snapshot only carries items whose body decodes.
    private var vocab: (item: Item, content: VocabContent)? {
        guard let item = entry.snapshot?.latestVocab, case .vocab(let content) = item.content else { return nil }
        return (item, content)
    }
}

private struct VocabBody: View {
    let vocab: VocabContent
    let isRead: Bool
    let isSmall: Bool
    @AppStorage(VocabLanguage.defaultsKey, store: VocabLanguage.defaults)
    private var chosenLanguage: VocabLanguage = .default

    var body: some View {
        let vocab = vocab.localized(to: chosenLanguage)
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: vocab.word)
                .font(.system(size: isSmall ? 24 : 30, weight: isRead ? .semibold : .bold, design: .rounded))
                // A phrase or idiom can run long: wrap to two lines, shrinking a little, then cut.
                .lineLimit(2)
                .minimumScaleFactor(0.5)
            if let line = vocab.pronunciationLine(withTag: isSmall) {
                Text(verbatim: line)
                    .font(.system(size: 13))
                    .opacity(0.7)
                    .lineLimit(1)
            }
            if let meaning = vocab.meanings.first?.definition {
                Text(verbatim: meaning)
                    .font(.system(size: 13))
                    .lineLimit(isSmall ? 3 : 2)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
