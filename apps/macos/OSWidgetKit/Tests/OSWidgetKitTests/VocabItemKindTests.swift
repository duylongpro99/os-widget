import Foundation
import SwiftUI
import Testing

@testable import OSWidgetKit

@Suite("Vocab item kinds")
struct VocabItemKindTests {
    /// 200 characters, the longest a pack item's text may be.
    private static let longText = String(
        String(repeating: "the long and winding road to mastering a second language ", count: 4).prefix(200)
    )

    private static func body(
        word: String = "break the ice", kind: String? = "idiom", ipa: String? = nil, pos: String? = nil,
        translated: Bool = true
    ) -> [String: JSONValue] {
        var body: [String: JSONValue] = [
            "word": .string(word),
            "meanings": .array([.object([
                "definition": .string("to make people feel more relaxed"),
                "examples": .array([.string("A game will break the ice.")]),
            ])]),
            "context": .string("He told a joke to break the ice."),
        ]
        if let kind { body["kind"] = .string(kind) }
        if let ipa { body["ipa"] = .string(ipa) }
        if let pos { body["pos"] = .string(pos) }
        if translated {
            body["translations"] = .object(["vi": .object([
                "gloss": .string("phá vỡ sự ngại ngùng"),
                "meanings": .array([.object([
                    "definition": .string("làm mọi người bớt ngại ngùng"),
                    "examples": .array([.string("Một trò chơi sẽ phá vỡ sự ngại ngùng.")]),
                ])]),
            ])])
        }
        return body
    }

    private static func vocab(_ body: [String: JSONValue]) -> VocabContent? {
        VocabContent(json: .object(body))
    }

    private static func item(_ body: [String: JSONValue]) -> Item {
        Item(
            id: "i", kind: "vocab", source: "pack", title: body["word"]?.stringValue ?? "",
            summary: "(idiom) to make people feel more relaxed", body: .object(body), createdAt: Date()
        )
    }

    // MARK: Decoding

    @Test func anIdiomDecodesWithoutIpaAndPos() throws {
        let vocab = try #require(Self.vocab(Self.body()))
        #expect(vocab.kind == .idiom)
        #expect(vocab.ipa == nil)
        #expect(vocab.pos == nil)
        #expect(vocab.word == "break the ice")
    }

    @Test func everyKindDecodesWithoutIpaAndPosExceptAWord() throws {
        for kind in ["phrase", "idiom", "collocation"] {
            #expect(Self.vocab(Self.body(kind: kind)) != nil, "\(kind)")
        }
        #expect(Self.vocab(Self.body(kind: "word")) == nil)
    }

    @Test func aWordWithoutIpaIsStillUndecodable() {
        #expect(Self.vocab(Self.body(kind: "word", pos: "noun")) == nil)
        #expect(Self.vocab(Self.body(kind: nil, pos: "noun")) == nil)
        #expect(ItemContent(kind: "vocab", body: .object(Self.body(kind: nil, pos: "noun"))) == .unknown)
    }

    @Test func aWordWithoutPosIsStillUndecodable() {
        #expect(Self.vocab(Self.body(kind: "word", ipa: "/x/")) == nil)
    }

    @Test func aBodyWithoutKindIsAWord() throws {
        let vocab = try #require(Self.vocab(Self.body(kind: nil, ipa: "/aɪs/", pos: "noun")))
        #expect(vocab.kind == .word)
        #expect(vocab.ipa == "/aɪs/")
        #expect(vocab.pos == "noun")
    }

    @Test func anUnknownKindIsAWordSoItNeedsIpaAndPos() throws {
        #expect(Self.vocab(Self.body(kind: "proverb")) == nil)
        #expect(Self.vocab(Self.body(kind: "")) == nil)
        let vocab = try #require(Self.vocab(Self.body(kind: "proverb", ipa: "/x/", pos: "noun")))
        #expect(vocab.kind == .word)
    }

    @Test func aBlankIpaOrPosCountsAsMissing() throws {
        let vocab = try #require(Self.vocab(Self.body(ipa: "  ", pos: "")))
        #expect(vocab.ipa == nil)
        #expect(vocab.pos == nil)
        #expect(Self.vocab(Self.body(kind: "word", ipa: " ", pos: "noun")) == nil)
    }

    @Test func nullIpaAndPosDecodeAsMissing() throws {
        var body = Self.body()
        body["ipa"] = .null
        body["pos"] = .null
        let vocab = try #require(Self.vocab(body))
        #expect(vocab.ipa == nil && vocab.pos == nil)
    }

    @Test func aPhraseKeepsItsPartOfSpeechWhenItHasOne() throws {
        let vocab = try #require(Self.vocab(Self.body(kind: "phrase", pos: "verb")))
        #expect(vocab.pos == "verb")
        #expect(vocab.tag == "verb")
    }

    // MARK: Tag

    @Test func theTagIsTheKindNameInTheLanguageTheMeaningsAreShownIn() throws {
        let vocab = try #require(Self.vocab(Self.body()))
        #expect(vocab.tag == "idiom")
        #expect(vocab.localized(to: .vietnamese).tag == "thành ngữ")
        #expect(vocab.localized(to: .english).tag == "idiom")
        let names = [VocabContent.Kind.phrase: ("cụm từ", "phrase"), .idiom: ("thành ngữ", "idiom"), .collocation: ("kết hợp từ", "collocation")]
        for (kind, (vi, en)) in names {
            #expect(VocabLanguage.vietnamese.labels.name(of: kind) == vi)
            #expect(VocabLanguage.english.labels.name(of: kind) == en)
        }
        #expect(VocabLanguage.vietnamese.labels.name(of: .word) == nil)
    }

    @Test func aWordsTagIsItsPartOfSpeech() throws {
        let vocab = try #require(Self.vocab(Self.body(kind: nil, ipa: "/aɪs/", pos: "noun")))
        #expect(vocab.tag == "noun")
        #expect(vocab.localized(to: .vietnamese).tag == "noun")
    }

    @Test func theIpaRowHasOnlyThePartsTheItemHas() throws {
        let idiom = try #require(Self.vocab(Self.body()))
        #expect(idiom.pronunciationLine(withTag: true) == "idiom")
        #expect(idiom.pronunciationLine(withTag: false) == nil)
        let word = try #require(Self.vocab(Self.body(kind: nil, ipa: "/aɪs/", pos: "noun")))
        #expect(word.pronunciationLine(withTag: true) == "/aɪs/ · noun")
        #expect(word.pronunciationLine(withTag: false) == "/aɪs/")
    }

    @Test func theDetailLineNamesTheKindWhenThereIsNoPartOfSpeech() {
        let item = Self.item(Self.body())
        #expect(ItemDetailContent.summary(of: item, language: .vietnamese) == "(thành ngữ) phá vỡ sự ngại ngùng")
        #expect(ItemDetailContent.summary(of: item, language: .english) == item.summary)
        let word = Self.item(Self.body(kind: nil, ipa: "/aɪs/", pos: "noun"))
        #expect(ItemDetailContent.summary(of: word, language: .vietnamese) == "(noun) phá vỡ sự ngại ngùng")
    }

    // MARK: Rendering

    /// Directory to write the renders to, for a person to look at; unset in ordinary runs.
    private static let renderDirectory = ProcessInfo.processInfo.environment["OSWIDGET_RENDER_DIR"]

    @MainActor
    private func render<V: View>(_ view: V, width: CGFloat, name: String, environment: [(String, Bool)] = []) throws -> CGSize {
        let renderer = ImageRenderer(content: view.frame(width: width).background(Color(white: 0.96)))
        renderer.scale = 2
        let image = try #require(renderer.cgImage, "\(name)")
        if let directory = Self.renderDirectory {
            let url = URL(fileURLWithPath: directory).appendingPathComponent("\(name).png")
            let rep = NSBitmapImageRep(cgImage: image)
            try #require(rep.representation(using: .png, properties: [:])).write(to: url)
        }
        return CGSize(width: CGFloat(image.width) / renderer.scale, height: CGFloat(image.height) / renderer.scale)
    }

    @MainActor
    @Test func anIdiomCardRendersInThePopupAtTheCardWidth() throws {
        for (name, word) in [("idiom", "break the ice"), ("long", Self.longText)] {
            let item = Self.item(Self.body(word: word))
            let size = try render(CardView(item: item), width: CardMetrics.width, name: "popup-\(name)")
            #expect(size.width == CardMetrics.width, "\(name)")
            #expect(size.height > 0 && size.height < 400, "\(name): \(size.height)")
        }
    }

    @MainActor
    @Test func aLongTitleKeepsThePopupCardShort() throws {
        let short = try render(CardView(item: Self.item(Self.body())), width: CardMetrics.width, name: "popup-short")
        let long = try render(CardView(item: Self.item(Self.body(word: Self.longText))), width: CardMetrics.width, name: "popup-long")
        // Two title lines at most, so the long title costs about one extra line.
        #expect(long.height - short.height < 40, "\(long.height - short.height)")
    }

    @MainActor
    @Test func anIdiomRowRendersInEachWidgetSizeWithinItsBudget() throws {
        let width: [WidgetSize: CGFloat] = [.small: 140, .medium: 300, .large: 300]
        for size in WidgetSize.allCases {
            for (name, word) in [("idiom", "break the ice"), ("long", Self.longText)] {
                let item = Self.item(Self.body(word: word))
                let rendered = try render(
                    CompactCardView(item: item, lines: size.leadRowLines), width: try #require(width[size]),
                    name: "compact-\(size.rawValue)-\(name)"
                )
                #expect(rendered.width == width[size], "\(size) \(name)")
                // The title is one line and the detail lines are bounded by the row's budget, so a 200
                // character title costs no more height than a short one.
                #expect(rendered.height < CGFloat(size.leadRowLines + 3) * 20, "\(size) \(name): \(rendered.height)")
            }
        }
    }

    @MainActor
    @Test func theDetailContentOfAnIdiomRenders() throws {
        let item = Self.item(Self.body(word: Self.longText))
        let size = try render(ItemDetailContent(item: item, textScale: 16.0 / 14.0), width: 560, name: "detail-content-long")
        #expect(size.width == 560)
        #expect(size.height > 0)
    }
}
