import Testing

@testable import OSWidgetKit

@Suite("ListExpansion")
struct ListExpansionTests {
    private let ids = ["new", "mid", "old"]

    @Test("the first visible item is always expanded, the others start collapsed")
    func newestExpanded() {
        let expansion = ListExpansion()
        #expect(expansion.isExpanded("new", in: ids))
        #expect(!expansion.isExpanded("mid", in: ids))
        #expect(!expansion.isExpanded("old", in: ids))
    }

    @Test("an empty list expands nothing")
    func emptyList() {
        #expect(!ListExpansion().isExpanded("x", in: []))
    }

    @Test("toggling a collapsed row expands it and reports it as expanded by the user")
    func toggleExpands() {
        var expansion = ListExpansion()
        let change = expansion.toggle("mid", in: ids)
        #expect(change == .expanded)
        #expect(expansion.isExpanded("mid", in: ids))
    }

    @Test("toggling an expanded row collapses it and reports it as collapsed")
    func toggleCollapses() {
        var expansion = ListExpansion()
        _ = expansion.toggle("mid", in: ids)
        let change = expansion.toggle("mid", in: ids)
        #expect(change == .collapsed)
        #expect(!expansion.isExpanded("mid", in: ids))
    }

    @Test("several rows can be open at once")
    func severalOpen() {
        var expansion = ListExpansion()
        _ = expansion.toggle("mid", in: ids)
        _ = expansion.toggle("old", in: ids)
        #expect(expansion.isExpanded("mid", in: ids))
        #expect(expansion.isExpanded("old", in: ids))
        #expect(expansion.isExpanded("new", in: ids))
    }

    @Test("the newest item cannot be collapsed and toggling it changes nothing")
    func newestStaysOpen() {
        var expansion = ListExpansion()
        let change = expansion.toggle("new", in: ids)
        #expect(change == .none)
        #expect(expansion.isExpanded("new", in: ids))
    }

    @Test("an id that is not in the list cannot be toggled")
    func unknownIDIgnored() {
        var expansion = ListExpansion()
        #expect(expansion.toggle("ghost", in: ids) == .none)
        #expect(expansion.focus("ghost", in: ids) == .none)
        #expect(!expansion.isExpanded("ghost", in: ids))
    }

    @Test("reconcile drops ids that left the list, so they stay collapsed if they come back")
    func reconcileDrops() {
        var expansion = ListExpansion()
        _ = expansion.toggle("old", in: ids)
        expansion.reconcile(with: ["new", "mid"])
        #expect(expansion.expandedIDs.isEmpty)
        #expect(!expansion.isExpanded("old", in: ids))
    }

    @Test("reconcile keeps ids that are still listed")
    func reconcileKeeps() {
        var expansion = ListExpansion()
        _ = expansion.toggle("mid", in: ids)
        expansion.reconcile(with: ["new", "mid"])
        #expect(expansion.isExpanded("mid", in: ["new", "mid"]))
    }

    @Test("a newer item arriving collapses the item that was the newest, which was not opened by the user")
    func newerItemArrives() {
        var expansion = ListExpansion()
        let withNewer = ["fresh"] + ids
        #expect(expansion.isExpanded("fresh", in: withNewer))
        #expect(!expansion.isExpanded("new", in: withNewer))
        _ = expansion.toggle("new", in: withNewer)
        #expect(expansion.isExpanded("new", in: withNewer))
    }

    @Test("focus expands a collapsed item and reports it as expanded by the user")
    func focusExpands() {
        var expansion = ListExpansion()
        let change = expansion.focus("old", in: ids)
        #expect(change == .expanded)
        #expect(expansion.isExpanded("old", in: ids))
    }

    @Test("focus on an item that is already open changes nothing")
    func focusAlreadyOpen() {
        var expansion = ListExpansion()
        _ = expansion.toggle("old", in: ids)
        #expect(expansion.focus("old", in: ids) == .none)
        #expect(expansion.isExpanded("old", in: ids))
    }

    @Test("focus on the newest item changes nothing because it is already expanded")
    func focusNewest() {
        var expansion = ListExpansion()
        #expect(expansion.focus("new", in: ids) == .none)
    }

    @Test("clear collapses everything the user opened")
    func clearCollapses() {
        var expansion = ListExpansion()
        _ = expansion.toggle("mid", in: ids)
        _ = expansion.toggle("old", in: ids)
        expansion.clear()
        #expect(expansion.expandedIDs.isEmpty)
        #expect(!expansion.isExpanded("mid", in: ids))
        #expect(expansion.isExpanded("new", in: ids))
    }

    @Test("only a change to expanded asks the view to mark the item read")
    func onlyExpandedMarksRead() {
        #expect(ListExpansion.Change.expanded.marksRead)
        #expect(!ListExpansion.Change.collapsed.marksRead)
        #expect(!ListExpansion.Change.none.marksRead)
    }
}
