import Foundation

/// What a vocab card shows for the translation language chosen in Settings: the translation's gloss and
/// meanings when the item has a translation into that language, otherwise the source meanings.
///
/// Only the gloss and the meanings are ever translated. The word, pronunciation, part of speech, context,
/// synonyms and antonyms are always read from `content` as sent. Every surface (list, popup, detail
/// window, widgets) resolves through `resolve`, fed the same stored setting, so they show the same
/// language.
public struct VocabDisplay: Sendable, Hashable {
    /// The setting value that follows the Mac's preferred language.
    public static let systemSetting = "system"

    /// The item as sent.
    public let content: VocabContent
    /// The translation's one-line meaning, or `nil` when the source meanings are shown.
    public let gloss: String?
    /// The meanings to show: the translation's, or the source's.
    public let meanings: [VocabContent.Meaning]
    /// The language code of the translation shown, or `nil` when the source meanings are shown.
    public let lang: String?

    /// The section labels in the language the meanings are shown in.
    public var labels: VocabLabels { VocabLabels.forLanguage(lang) }

    /// The tag shown where the part of speech goes: the part of speech when there is one, else the kind's
    /// name in the language the meanings are shown in. `nil` only for a word without a part of speech,
    /// which cannot be decoded from a body.
    public var tag: String? {
        content.pos ?? labels.name(of: content.kind)
    }

    /// "ipa · tag", with only the parts the item has, or `nil` when it has neither. A widget that shows the
    /// tag elsewhere asks for the pronunciation alone.
    public func pronunciationLine(withTag: Bool) -> String? {
        let parts = [content.ipa, withTag ? tag : nil].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// Resolves what to show for `setting`:
    /// - `system`: the language code of the first preferred language, used when the item has a translation
    ///   into it, else the source;
    /// - a language code: that translation when the item has it, else the source.
    public static func resolve(
        content: VocabContent,
        setting: String,
        preferredLanguages: [String] = Locale.preferredLanguages
    ) -> VocabDisplay {
        if let code = languageCode(setting: setting, preferredLanguages: preferredLanguages),
           let translation = content.translations[code] {
            return VocabDisplay(content: content, gloss: translation.gloss, meanings: translation.meanings, lang: code)
        }
        return VocabDisplay(content: content, gloss: nil, meanings: content.meanings, lang: nil)
    }

    /// The language code `setting` asks for, or `nil` when the Mac's preferred language has no code.
    public static func languageCode(setting: String, preferredLanguages: [String]) -> String? {
        let trimmed = setting.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard trimmed.isEmpty || trimmed == systemSetting else { return trimmed }
        return preferredLanguages.first.flatMap {
            Locale(identifier: $0).language.languageCode?.identifier.lowercased()
        }
    }
}
