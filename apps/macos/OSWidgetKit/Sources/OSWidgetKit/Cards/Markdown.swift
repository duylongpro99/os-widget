import Foundation

/// Inline markdown from item content.
///
/// Only inline syntax is interpreted and whitespace is kept. Raw HTML is never rendered: it stays in the
/// text as typed. A link survives only when `URLPolicy.isOpenable` accepts it, and it opens only when
/// the user clicks it. Markdown images are never loaded; their alt text stays as plain text.
public enum Markdown {
    private static let options = AttributedString.MarkdownParsingOptions(
        interpretedSyntax: .inlineOnlyPreservingWhitespace,
        failurePolicy: .returnPartiallyParsedIfPossible
    )

    public static func attributed(_ source: String) -> AttributedString {
        var result = (try? AttributedString(markdown: source, options: options)) ?? AttributedString(source)
        for run in result.runs {
            if let link = run.link, !URLPolicy.isOpenable(link) {
                result[run.range].link = nil
            }
            if run.imageURL != nil {
                result[run.range].imageURL = nil
            }
        }
        return result
    }

    /// The readable text of inline markdown, for places that show one plain line such as the widget:
    /// emphasis, code and strike-through markers are removed with their text kept, a link shows its label,
    /// an image its alt text, or nothing without one. Raw HTML stays as typed, as in `attributed`.
    public static func plainText(_ source: String) -> String {
        guard let parsed = try? AttributedString(markdown: source, options: options) else { return source }
        // An image with no alt text parses to the object replacement character.
        return String(parsed.characters.filter { $0 != "\u{FFFC}" })
    }
}
