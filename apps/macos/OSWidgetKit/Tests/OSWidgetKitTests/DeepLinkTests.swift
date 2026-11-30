import Foundation
import OSWidgetKit
import Testing

/// The link a widget tap sends to the app: `whatsup://item/<id>`, and nothing else.
struct DeepLinkTests {
    @Test func buildsTheItemLink() {
        #expect(DeepLink.url(forItem: "abc-123").absoluteString == "whatsup://item/abc-123")
    }

    @Test func parsesTheItemLink() throws {
        let url = try #require(URL(string: "whatsup://item/abc-123"))
        #expect(DeepLink.itemID(from: url) == "abc-123")
    }

    @Test(arguments: ["abc", "a b", "a/b", "a?b#c", "100%", "tiếng việt", "a+b&c=d", "..", "x:y@z"])
    func roundTripsAnyID(id: String) {
        #expect(DeepLink.itemID(from: DeepLink.url(forItem: id)) == id)
    }

    @Test func encodedSlashStaysInsideOneID() throws {
        let url = DeepLink.url(forItem: "a/b")
        #expect(url.absoluteString == "whatsup://item/a%2Fb")
        #expect(DeepLink.itemID(from: url) == "a/b")
    }

    @Test(arguments: [
        "whatsup://item",
        "whatsup://item/",
        "whatsup://item//",
        "whatsup://item/a/b",
        "whatsup://item/a/",
        "whatsup://items/a",
        "whatsup://other/a",
        "whatsup:///a",
        "whatsup://item/a?x=1",
        "whatsup://item/a#frag",
        "whatsup://user@item/a",
        "whatsup://item:80/a",
        "whatsup:item/a",
        "https://item/a",
        "oswidget://item/a",
        "item/a",
    ])
    func anythingElseIsNil(text: String) throws {
        let url = try #require(URL(string: text))
        #expect(DeepLink.itemID(from: url) == nil)
    }

    @Test func schemeAndHostIgnoreCase() throws {
        let url = try #require(URL(string: "WhatsUp://ITEM/abc"))
        #expect(DeepLink.itemID(from: url) == "abc")
    }
}
