import Testing

@testable import OSWidgetKit

@Suite("DetailSelection")
struct DetailSelectionTests {
    private let ids = ["a", "b", "c", "d"]

    @Test("nothing is selected until an item is shown")
    func startsEmpty() {
        let selection = DetailSelection()
        #expect(selection.selectedID == nil)
    }

    @Test("showing a listed item selects it and reports it as newly shown")
    func showSelects() {
        var selection = DetailSelection()
        #expect(selection.show("b", in: ids) == "b")
        #expect(selection.selectedID == "b")
    }

    @Test("showing an id that is not listed falls back to the newest item")
    func showUnknown() {
        var selection = DetailSelection()
        #expect(selection.show("zzz", in: ids) == "a")
        #expect(selection.selectedID == "a")
    }

    @Test("showing anything in an empty list selects nothing")
    func showInEmpty() {
        var selection = DetailSelection()
        #expect(selection.show("a", in: []) == nil)
        #expect(selection.selectedID == nil)
    }

    @Test("previous and next move by one and stop at the ends")
    func stepBounds() {
        var selection = DetailSelection()
        _ = selection.show("a", in: ids)
        #expect(!selection.canStep(.previous, in: ids))
        #expect(selection.canStep(.next, in: ids))
        #expect(selection.step(.previous, in: ids) == nil)
        #expect(selection.step(.next, in: ids) == "b")
        #expect(selection.step(.next, in: ids) == "c")
        #expect(selection.step(.next, in: ids) == "d")
        #expect(!selection.canStep(.next, in: ids))
        #expect(selection.step(.next, in: ids) == nil)
        #expect(selection.selectedID == "d")
        #expect(selection.step(.previous, in: ids) == "c")
    }

    @Test("stepping with nothing selected does nothing")
    func stepWithoutSelection() {
        var selection = DetailSelection()
        #expect(!selection.canStep(.next, in: ids))
        #expect(selection.step(.next, in: ids) == nil)
    }

    @Test("deleting a middle item selects the one after it")
    func deleteMiddle() {
        var selection = DetailSelection()
        _ = selection.show("b", in: ids)
        #expect(selection.reconcile(with: ["a", "c", "d"]) == "c")
        #expect(selection.selectedID == "c")
    }

    @Test("deleting the last item selects the one before it")
    func deleteLast() {
        var selection = DetailSelection()
        _ = selection.show("d", in: ids)
        #expect(selection.reconcile(with: ["a", "b", "c"]) == "c")
    }

    @Test("deleting the first item selects the one after it")
    func deleteFirst() {
        var selection = DetailSelection()
        _ = selection.show("a", in: ids)
        #expect(selection.reconcile(with: ["b", "c", "d"]) == "b")
    }

    @Test("when the neighbour disappears too, the nearest remaining item is selected")
    func deleteRun() {
        var selection = DetailSelection()
        _ = selection.show("b", in: ids)
        #expect(selection.reconcile(with: ["a", "d"]) == "d")
        #expect(selection.selectedID == "d")
    }

    @Test("an item that arrives does not move the selection")
    func newItemArrives() {
        var selection = DetailSelection()
        _ = selection.show("b", in: ids)
        #expect(selection.reconcile(with: ["new"] + ids) == nil)
        #expect(selection.selectedID == "b")
    }

    @Test("a change that removes another item keeps the selection and reports nothing to mark")
    func otherItemRemoved() {
        var selection = DetailSelection()
        _ = selection.show("b", in: ids)
        #expect(selection.reconcile(with: ["a", "b", "d"]) == nil)
        #expect(selection.selectedID == "b")
    }

    @Test("when no items remain nothing is selected")
    func allGone() {
        var selection = DetailSelection()
        _ = selection.show("b", in: ids)
        #expect(selection.reconcile(with: []) == nil)
        #expect(selection.selectedID == nil)
    }

    @Test("after the list was emptied, the first item to arrive is shown")
    func arrivalAfterEmpty() {
        var selection = DetailSelection()
        _ = selection.show("b", in: ids)
        _ = selection.reconcile(with: [])
        #expect(selection.reconcile(with: ["x"]) == "x")
        #expect(selection.selectedID == "x")
    }

    @Test("a list that changes before anything was shown selects nothing")
    func changeBeforeShow() {
        var selection = DetailSelection()
        #expect(selection.reconcile(with: ids) == nil)
        #expect(selection.selectedID == nil)
    }

    @Test("clearing forgets the shown item and stops following the list")
    func clearForgets() {
        var selection = DetailSelection()
        _ = selection.show("b", in: ids)
        selection.clear()
        #expect(selection.selectedID == nil)
        #expect(selection.reconcile(with: ids) == nil)
    }

    @Test("stepping uses the order of the ids it is given")
    func stepFollowsOrder() {
        var selection = DetailSelection()
        _ = selection.show("c", in: ids)
        let reordered = ["c", "a", "b", "d"]
        #expect(selection.step(.next, in: reordered) == "a")
    }
}
