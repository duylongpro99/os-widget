import Foundation
import Testing
@testable import OSWidgetKit

/// A generator that replays fixed values, so a test chooses what the opener picks.
private struct ScriptedGenerator: RandomNumberGenerator {
    var values: [UInt64]
    mutating func next() -> UInt64 {
        values.isEmpty ? 0 : values.removeFirst()
    }
}

@Suite("Greeting")
struct GreetingTests {
    private func item(kind: String, source: String = "mail") -> Item {
        Item(id: "a", kind: kind, source: source, title: "t", summary: "s", createdAt: TestData.now)
    }

    @Test func notificationNamesTheSource() {
        #expect(Greeting.line(for: item(kind: "notification")) == "mail có tin cho bạn")
    }

    @Test func vocabHasAFixedLine() {
        let vocab = Item(
            id: "v", kind: "vocab", source: "dict", title: "t", summary: "s",
            body: .object([
                "word": .string("serendipity"),
                "ipa": .string("/x/"),
                "pos": .string("noun"),
                "meanings": .array([.object(["definition": .string("a happy accident")])]),
            ]),
            createdAt: TestData.now
        )
        #expect(Greeting.line(for: vocab) == "Từ mới giờ này nè")
    }

    @Test func genericReportNamesTheSource() {
        let generic = Item(
            id: "g", kind: "generic", source: "ci", title: "t", summary: "s",
            body: .object(["blocks": .array([])]), createdAt: TestData.now
        )
        #expect(Greeting.line(for: generic) == "ci vừa gửi báo cáo")
    }

    @Test func unknownKindFallsBack() {
        #expect(Greeting.line(for: item(kind: "something-new")) == "Có tin mới cho bạn")
    }

    @Test func openersAreTheFourFriendlyOnes() {
        #expect(Set(Greeting.openers) == ["What's up!", "Yo!", "Ê!", "Hey!"])
    }

    @Test func openerWithoutAPreviousCanBeAnyOfThem() {
        for (index, expected) in Greeting.openers.enumerated() {
            var generator = ScriptedGenerator(values: [UInt64(index)])
            #expect(Greeting.opener(previous: nil, using: &generator) == expected)
        }
    }

    @Test func openerNeverRepeatsThePrevious() {
        for previous in Greeting.openers {
            for value in 0..<8 {
                var generator = ScriptedGenerator(values: [UInt64(value)])
                #expect(Greeting.opener(previous: previous, using: &generator) != previous)
            }
        }
    }

    @Test func openerReachesEveryOtherOpener() {
        let previous = Greeting.openers[0]
        var seen = Set<String>()
        for value in 0..<8 {
            var generator = ScriptedGenerator(values: [UInt64(value)])
            seen.insert(Greeting.opener(previous: previous, using: &generator))
        }
        #expect(seen == Set(Greeting.openers).subtracting([previous]))
    }

    @Test func unknownPreviousIsTreatedAsNone() {
        var generator = ScriptedGenerator(values: [0])
        #expect(Greeting.opener(previous: "Howdy", using: &generator) == Greeting.openers[0])
    }

    @Test func systemGeneratorNeverRepeatsAcrossManyRounds() {
        var previous: String?
        for _ in 0..<200 {
            let next = Greeting.opener(previous: previous)
            #expect(next != previous)
            previous = next
        }
    }
}
