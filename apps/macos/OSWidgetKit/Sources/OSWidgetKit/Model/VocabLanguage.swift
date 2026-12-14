import Foundation

/// The section labels of a vocab item in one language. The labels follow the language the meanings are
/// actually shown in, so one item never mixes two languages: Vietnamese for a Vietnamese translation,
/// English for the source meanings and for any other language.
public struct VocabLabels: Sendable, Hashable {
    public let meanings: String
    public let context: String
    public let synonyms: String
    public let antonyms: String
    public let phrase: String
    public let idiom: String
    public let collocation: String

    public static let english = VocabLabels(
        meanings: "Meanings", context: "Context", synonyms: "Synonyms", antonyms: "Antonyms",
        phrase: "phrase", idiom: "idiom", collocation: "collocation"
    )

    public static let vietnamese = VocabLabels(
        meanings: "Nghĩa", context: "Ngữ cảnh", synonyms: "Đồng nghĩa", antonyms: "Trái nghĩa",
        phrase: "cụm từ", idiom: "thành ngữ", collocation: "kết hợp từ"
    )

    /// The labels for meanings shown in `lang`; `nil` means the source meanings.
    public static func forLanguage(_ lang: String?) -> VocabLabels {
        lang == "vi" ? .vietnamese : .english
    }

    /// The name of an item kind, or `nil` for a word, which is named by its part of speech.
    public func name(of kind: VocabContent.Kind) -> String? {
        switch kind {
        case .word: nil
        case .phrase: phrase
        case .idiom: idiom
        case .collocation: collocation
        }
    }
}
