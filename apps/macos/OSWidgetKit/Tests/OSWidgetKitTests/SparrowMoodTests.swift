import Testing

@testable import OSWidgetKit

/// Sẻ's pose on the items widget and on the vocab widget.
struct SparrowMoodTests {
    private func notification(_ id: String, read: Bool) -> Item {
        TestData.item(id, read: read)
    }

    private func vocab(read: Bool) -> Item {
        Item(
            id: "v", kind: "vocab", source: "dict", title: "t", summary: "s",
            body: .object([
                "word": .string("serendipity"),
                "ipa": .string("/x/"),
                "pos": .string("noun"),
                "meanings": .array([.object(["definition": .string("a happy accident")])]),
            ]),
            createdAt: TestData.now,
            readAt: read ? TestData.now : nil
        )
    }

    private func snapshot(items: [Item], latestVocab: Item? = nil) -> WidgetSnapshot {
        WidgetSnapshot(
            items: items, unreadCount: items.count(where: { !$0.isRead }), nextExpiry: nil, latestVocab: latestVocab)
    }

    // MARK: Items widget

    @Test func itemsPoseWithoutSnapshotIsOffline() {
        #expect(SparrowMood.pose(for: nil) == .offline)
    }

    @Test func itemsPoseOfEmptyStoreIsQuiet() {
        #expect(SparrowMood.pose(for: .empty) == .quiet)
    }

    @Test func itemsPoseWithAnyUnreadIsUnread() {
        let items = [notification("a", read: true), notification("b", read: false)]
        #expect(SparrowMood.pose(for: snapshot(items: items)) == .unread)
    }

    @Test func itemsPoseWhenAllReadIsIdle() {
        #expect(SparrowMood.pose(for: snapshot(items: [notification("a", read: true)])) == .idle)
    }

    // MARK: Vocab widget

    @Test func vocabPoseWithoutSnapshotIsOffline() {
        #expect(SparrowMood.vocabPose(for: nil) == .offline)
    }

    @Test func vocabPoseWithoutVocabItemIsQuiet() {
        let unreadOther = snapshot(items: [notification("a", read: false)])
        #expect(SparrowMood.vocabPose(for: unreadOther) == .quiet)
        #expect(SparrowMood.vocabPose(for: .empty) == .quiet)
    }

    @Test func vocabPoseWithUnreadWordIsUnreadEvenWhenEverythingElseIsRead() {
        let word = vocab(read: false)
        let items = [word, notification("a", read: true), notification("b", read: true)]
        #expect(SparrowMood.vocabPose(for: snapshot(items: items, latestVocab: word)) == .unread)
    }

    @Test func vocabPoseWithReadWordIsIdleWhateverOthersAreUnread() {
        let word = vocab(read: true)
        let items = [word] + (1...3).map { notification("n\($0)", read: false) }
        let shot = snapshot(items: items, latestVocab: word)
        #expect(shot.unreadCount == 3)
        #expect(SparrowMood.vocabPose(for: shot) == .idle)
    }
}
