import Foundation
import SwiftUI

/// The language vocab meanings are shown in, chosen in Settings. English shows the meanings as sent; any
/// other language shows the item's translation into it when the item has one, and English otherwise. The
/// section labels of a vocab item follow the language its meanings are actually shown in, so one item
/// never mixes two languages.
///
/// The choice lives in the App Group's user defaults, so the app and the widgets read the same value.
public enum VocabLanguage: String, CaseIterable, Identifiable, Sendable {
    case english = "en"
    case vietnamese = "vi"

    public static let defaultsKey = "vocab_language"
    public static let `default`: VocabLanguage = .vietnamese

    public var id: String { rawValue }

    /// The language's name in itself, for the picker.
    public var name: String {
        switch self {
        case .english: "English"
        case .vietnamese: "Tiếng Việt"
        }
    }

    /// The defaults shared with the widgets, or the process's own when there is no App Group (tests,
    /// previews).
    // UserDefaults is documented as thread-safe.
    nonisolated(unsafe) public static let defaults: UserDefaults = {
        if let groupID = Bundle.main.object(forInfoDictionaryKey: StoreLocation.appGroupInfoKey) as? String,
           !groupID.isEmpty, !groupID.hasPrefix("$("),
           let shared = UserDefaults(suiteName: groupID) {
            return shared
        }
        return .standard
    }()

    public var labels: VocabLabels {
        switch self {
        case .english:
            VocabLabels(
                meanings: "Meanings", context: "Context", synonyms: "Synonyms", antonyms: "Antonyms",
                phrase: "phrase", idiom: "idiom", collocation: "collocation"
            )
        case .vietnamese:
            VocabLabels(
                meanings: "Nghĩa", context: "Ngữ cảnh", synonyms: "Đồng nghĩa", antonyms: "Trái nghĩa",
                phrase: "cụm từ", idiom: "thành ngữ", collocation: "kết hợp từ"
            )
        }
    }

    /// The notice Google's terms require wherever its translation is shown, or `nil` for other providers.
    public static func attribution(provider: String?) -> String? {
        provider?.lowercased() == "google" ? "Translated by Google" : nil
    }
}

/// The section labels of a vocab item in one language.
public struct VocabLabels: Sendable, Hashable {
    public let meanings: String
    public let context: String
    public let synonyms: String
    public let antonyms: String
    public let phrase: String
    public let idiom: String
    public let collocation: String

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
