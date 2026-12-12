import SwiftUI

/// The full content of one item without its title row or footer: the summary, then everything the body
/// holds for its kind. The expanded card in the item list and the detail window both draw it under their
/// own header, so a kind is laid out in one place.
///
/// Links open through the environment's `OpenURLAction`, so the host decides what else happens when one
/// opens. Every text is shown as typed except the inline markdown that `Markdown` allows.
public struct ItemDetailContent: View {
    let item: Item
    let tint: Color
    let textScale: CGFloat
    @AppStorage(VocabLanguage.defaultsKey, store: VocabLanguage.defaults)
    private var vocabLanguage: VocabLanguage = .default

    /// `tint` colours the synonym chips and the quote bar of vocab examples. `textScale` multiplies every
    /// text size: 1 for the list, larger for the window.
    public init(item: Item, tint: Color = .secondary, textScale: CGFloat = 1) {
        self.item = item
        self.tint = tint
        self.textScale = textScale
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !summary.isEmpty {
                Text(summary)
                    .foregroundStyle(.secondary)
            }
            switch item.content {
            case .notification(let text):
                if let text, !text.isEmpty {
                    Text(Markdown.attributed(text))
                }
            case .generic(let blocks):
                ForEach(Array(GenericCardView.renderedBlocks(blocks).enumerated()), id: \.offset) { _, block in
                    BlockView(block: block)
                }
            case .vocab(let vocab):
                VocabDetailSections(vocab: vocab.localized(to: vocabLanguage), tint: tint)
            case .unknown:
                EmptyView()
            }
        }
        .font(.system(size: 14 * textScale))
        .environment(\.detailTextScale, textScale)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The item's summary. A vocab summary repeats the first English meaning, so a translated vocab item
    /// shows its part of speech and the translation's gloss in its place.
    private var summary: String { Self.summary(of: item, language: vocabLanguage) }

    nonisolated static func summary(of item: Item, language: VocabLanguage) -> String {
        if case .vocab(let vocab) = item.content {
            let localized = vocab.localized(to: language)
            if let gloss = localized.gloss {
                return localized.tag.map { "(\($0)) \(gloss)" } ?? gloss
            }
        }
        return item.summary
    }
}

extension EnvironmentValues {
    /// Multiplies the text sizes of the detail content, generic blocks included: 1 everywhere but the window.
    @Entry var detailTextScale: CGFloat = 1
}

/// Every meaning with its examples, the context, and the synonyms and antonyms as chips. The labels are
/// in the language the meanings are shown in.
private struct VocabDetailSections: View {
    let vocab: VocabContent
    let tint: Color
    @Environment(\.detailTextScale) private var scale

    var body: some View {
        let labels = vocab.language.labels
        VStack(alignment: .leading, spacing: 14) {
            section(labels.meanings) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(vocab.meanings.enumerated()), id: \.offset) { index, meaning in
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(verbatim: "\(index + 1)")
                                .font(.system(size: 13 * scale, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                                .frame(width: 16 * scale, alignment: .leading)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(verbatim: meaning.definition)
                                ForEach(meaning.examples, id: \.self) { example in
                                    Text(verbatim: "“\(example)”")
                                        .italic()
                                        .foregroundStyle(.secondary)
                                        .padding(.leading, 9)
                                        .overlay(alignment: .leading) {
                                            Rectangle().fill(tint).frame(width: 2)
                                        }
                                }
                            }
                        }
                    }
                }
            }
            if let context = vocab.context, !context.isEmpty {
                section(labels.context) { Text(verbatim: context) }
            }
            if !vocab.synonyms.isEmpty {
                section(labels.synonyms) { Chips(words: vocab.synonyms, tint: tint, outlined: false) }
            }
            if !vocab.antonyms.isEmpty {
                section(labels.antonyms) { Chips(words: vocab.antonyms, tint: tint, outlined: true) }
            }
            if let attribution = VocabLanguage.attribution(provider: vocab.translationProvider) {
                Text(verbatim: attribution)
                    .font(.system(size: 11 * scale))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func section(_ label: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 12.5 * scale, weight: .semibold))
                .foregroundStyle(.secondary)
            content()
        }
    }
}

private struct Chips: View {
    let words: [String]
    let tint: Color
    let outlined: Bool
    @Environment(\.detailTextScale) private var scale

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(words, id: \.self) { word in
                Text(verbatim: word)
                    .font(.system(size: 13 * scale))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background {
                        if outlined {
                            Capsule().strokeBorder(.secondary.opacity(0.35), lineWidth: 1)
                        } else {
                            Capsule().fill(tint.opacity(0.35))
                        }
                    }
            }
        }
    }
}

/// Lays children out left to right and wraps to a new row when the next one does not fit.
private struct FlowLayout: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(width: bounds.width, subviews: subviews)
        for (subview, origin) in zip(subviews, result.origins) {
            subview.place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y), proposal: .unspecified)
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (size: CGSize, origins: [CGPoint]) {
        var origins: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, usedWidth: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            usedWidth = max(usedWidth, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return (CGSize(width: usedWidth, height: y + rowHeight), origins)
    }
}
