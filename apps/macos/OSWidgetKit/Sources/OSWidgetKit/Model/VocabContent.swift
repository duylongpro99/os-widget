import Foundation

/// The body of a `vocab` item (architecture §3.2): one word, phrase, idiom or collocation with its meanings.
///
/// Decoding is lenient where the server is strict: an optional field of the wrong type is dropped and the
/// rest still decodes. A missing or blank required field (`word`, `ipa` and `pos` for a word, or no meaning
/// with a `definition`) makes the body undecodable, so the item shows with the fallback card.
public struct VocabContent: Sendable, Hashable {
    public struct Meaning: Sendable, Hashable {
        public var definition: String
        public var examples: [String]

        public init(definition: String, examples: [String] = []) {
            self.definition = definition
            self.examples = examples
        }
    }

    /// The meanings in another language, as the server sent them.
    public struct Translation: Sendable, Hashable {
        /// Short meaning of the word; one line.
        public var gloss: String
        public var meanings: [Meaning]
        /// The service that translated it, such as `google`.
        public var provider: String?

        public init(gloss: String, meanings: [Meaning], provider: String? = nil) {
            self.gloss = gloss
            self.meanings = meanings
            self.provider = provider
        }
    }

    /// What the item is. A body without `kind`, or with a kind this app does not know, is a word.
    public enum Kind: String, Sendable, Hashable, CaseIterable {
        case word, phrase, idiom, collocation
    }

    /// The item's text; for a phrase, idiom or collocation it holds several words.
    public var word: String
    public var kind: Kind
    /// Pronunciation; always present for a word, optional otherwise.
    public var ipa: String?
    /// Part of speech, for example `noun`; always present for a word, optional otherwise.
    public var pos: String?
    /// Pronunciation audio as sent. It is checked with `URLPolicy` before it is loaded.
    public var audioURL: String?
    /// At least one meaning.
    public var meanings: [Meaning]
    public var context: String?
    public var synonyms: [String]
    public var antonyms: [String]
    /// Translations keyed by language code, such as `vi`.
    public var translations: [String: Translation]
    /// The language `meanings` are in: English as sent, or the language `localized(to:)` chose.
    public private(set) var language: VocabLanguage = .english
    /// The service that translated `meanings`, or `nil` when they are the English source.
    public private(set) var translationProvider: String?
    /// The translation's one-line meaning, or `nil` when `meanings` are the English source.
    public private(set) var gloss: String?

    public init(
        word: String,
        kind: Kind = .word,
        ipa: String?,
        pos: String?,
        audioURL: String? = nil,
        meanings: [Meaning],
        context: String? = nil,
        synonyms: [String] = [],
        antonyms: [String] = [],
        translations: [String: Translation] = [:]
    ) {
        self.word = word
        self.kind = kind
        self.ipa = ipa
        self.pos = pos
        self.audioURL = audioURL
        self.meanings = meanings
        self.context = context
        self.synonyms = synonyms
        self.antonyms = antonyms
        self.translations = translations
    }

    /// This content with its meanings in `language` when the item carries a usable translation into it;
    /// otherwise unchanged, in English. `language` then says which one the meanings are in, so the labels
    /// around them can follow.
    public func localized(to language: VocabLanguage) -> VocabContent {
        guard language != .english,
              let translation = translations[language.rawValue],
              !translation.meanings.isEmpty
        else { return self }
        var copy = self
        copy.meanings = translation.meanings
        copy.language = language
        copy.translationProvider = translation.provider
        copy.gloss = translation.gloss
        return copy
    }

    /// The tag shown where the part of speech goes: the part of speech when there is one, else the kind's
    /// name in the language the meanings are shown in. `nil` only for a word without a part of speech,
    /// which cannot be decoded from a body.
    public var tag: String? {
        pos ?? language.labels.name(of: kind)
    }

    /// "ipa · tag", with only the parts the item has, or `nil` when it has neither. A widget that shows the
    /// tag elsewhere asks for the pronunciation alone.
    public func pronunciationLine(withTag: Bool) -> String? {
        let parts = [ipa, withTag ? tag : nil].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// The content of `body`, or `nil` when a required field is missing or blank.
    public init?(json body: JSONValue?) {
        guard let body, let word = Self.nonBlank(body["word"]) else { return nil }
        let kind = Self.nonBlank(body["kind"]).flatMap(Kind.init(rawValue:)) ?? .word
        let ipa = Self.nonBlank(body["ipa"])
        let pos = Self.nonBlank(body["pos"])
        if kind == .word, ipa == nil || pos == nil { return nil }
        let meanings = (body["meanings"]?.arrayValue ?? []).compactMap { meaning -> Meaning? in
            Self.meaning(meaning)
        }
        guard !meanings.isEmpty else { return nil }
        var translations: [String: Translation] = [:]
        if case .object(let entries) = body["translations"] {
            for (code, entry) in entries {
                guard let gloss = Self.nonBlank(entry["gloss"]) else { continue }
                let meanings = (entry["meanings"]?.arrayValue ?? []).compactMap(Self.meaning)
                guard !meanings.isEmpty else { continue }
                translations[code] = Translation(gloss: gloss, meanings: meanings, provider: Self.nonBlank(entry["provider"]))
            }
        }
        self.init(
            word: word,
            kind: kind,
            ipa: ipa,
            pos: pos,
            audioURL: Self.nonBlank(body["audio_url"]),
            meanings: meanings,
            context: Self.nonBlank(body["context"]),
            synonyms: Self.strings(body["synonyms"]),
            antonyms: Self.strings(body["antonyms"]),
            translations: translations
        )
    }

    private static func meaning(_ value: JSONValue) -> Meaning? {
        guard let definition = nonBlank(value["definition"]) else { return nil }
        return Meaning(definition: definition, examples: strings(value["examples"]))
    }

    /// The trimmed string in `value`, or `nil` when it is not a string or is blank.
    private static func nonBlank(_ value: JSONValue?) -> String? {
        guard let string = value?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines),
              !string.isEmpty
        else { return nil }
        return string
    }

    /// The non-blank strings of an array. Anything that is not an array gives an empty list; elements that
    /// are not strings are skipped.
    private static func strings(_ value: JSONValue?) -> [String] {
        (value?.arrayValue ?? []).compactMap(nonBlank)
    }
}
