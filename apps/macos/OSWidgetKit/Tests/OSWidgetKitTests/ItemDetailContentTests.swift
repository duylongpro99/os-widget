import Foundation
import SwiftUI
import Testing

@testable import OSWidgetKit

@Suite("ItemDetailContent")
struct ItemDetailContentTests {
    private static let blocks: [String: JSONValue] = [
        "heading": .object(["type": .string("heading"), "text": .string("Tổng quan")]),
        "text": .object(["type": .string("text"), "markdown": .string("Tuần này *ổn định*.")]),
        "fields": .object(["type": .string("fields"), "items": .array([
            .object(["label": .string("Mục"), "value": .string("42")]),
        ])]),
        "list": .object(["type": .string("list"), "items": .array([.string("Một"), .string("Hai")]), "ordered": .bool(true)]),
        "image alt": .object(["type": .string("image"), "url": .string("not a url"), "alt": .string("Biểu đồ")]),
        "code": .object(["type": .string("code"), "text": .string("swift test"), "language": .string("sh")]),
    ]

    @MainActor
    private func height(of block: JSONValue, scale: CGFloat) throws -> CGFloat {
        let item = Item(
            id: "g", kind: "generic", source: "s", title: "T", summary: "",
            body: .object(["blocks": .array([block])]), createdAt: Date()
        )
        let renderer = ImageRenderer(content: ItemDetailContent(item: item, textScale: scale).frame(width: 400))
        let image = try #require(renderer.cgImage)
        return CGFloat(image.height) / renderer.scale
    }

    @MainActor
    @Test("a larger text scale enlarges every kind of generic block", arguments: blocks.keys.sorted())
    func genericBlocksScale(kind: String) throws {
        let block = try #require(Self.blocks[kind])
        #expect(try height(of: block, scale: 1.5) > height(of: block, scale: 1), "\(kind)")
    }
}
