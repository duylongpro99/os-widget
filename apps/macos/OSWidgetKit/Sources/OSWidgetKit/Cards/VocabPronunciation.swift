import SwiftUI

/// The pronunciation and the tag of a vocab item on one line: "/ipa/ · noun", "thành ngữ" alone for an idiom
/// without a pronunciation. The tag is the part of speech, or the kind's name when there is none. `vocab`
/// should already be localized, so the kind's name is in the language the meanings are shown in.
public struct VocabPronunciation: View {
    let vocab: VocabContent
    let size: CGFloat

    public init(vocab: VocabContent, size: CGFloat) {
        self.vocab = vocab
        self.size = size
    }

    public var body: some View {
        if let ipa = vocab.ipa {
            Text(verbatim: ipa).font(.system(size: size)).lineLimit(1)
        }
        if let tag = vocab.tag {
            Text(verbatim: vocab.ipa == nil ? tag : "· \(tag)")
                .font(.system(size: size))
                .opacity(vocab.ipa == nil ? 1 : 0.6)
                .lineLimit(1)
        }
    }
}
