import SwiftUI

/// The pronunciation and the tag of a vocab item on one line: "/ipa/ · noun", "thành ngữ" alone for an idiom
/// without a pronunciation. The tag is the part of speech, or the kind's name when there is none, in the
/// language the meanings are shown in.
public struct VocabPronunciation: View {
    let display: VocabDisplay
    let size: CGFloat

    public init(display: VocabDisplay, size: CGFloat) {
        self.display = display
        self.size = size
    }

    public var body: some View {
        let ipa = display.content.ipa
        if let ipa {
            Text(verbatim: ipa).font(.system(size: size)).lineLimit(1)
        }
        if let tag = display.tag {
            Text(verbatim: ipa == nil ? tag : "· \(tag)")
                .font(.system(size: size))
                .opacity(ipa == nil ? 1 : 0.6)
                .lineLimit(1)
        }
    }
}
