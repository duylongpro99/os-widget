import Foundation

/// Which item the detail window shows. Every call takes the ids currently listed, newest first, and
/// returns the id that just became the shown item when it changed, so the window marks exactly that item
/// read; it returns `nil` when nothing new is shown.
public struct DetailSelection: Sendable, Equatable {
    /// A step along the sidebar: `.previous` is the item above the shown one, `.next` the one below.
    public enum Direction: Sendable, Hashable {
        case previous
        case next
    }

    /// The shown item, or `nil` when none is shown or no items remain.
    public private(set) var selectedID: String?
    /// The ids at the last call, so an item that disappears can be replaced by its neighbour.
    private var lastIDs: [String] = []
    /// True once the shown item was lost with no item left, so the next item to arrive is shown.
    private var awaitingItem = false

    public init() {}

    /// Shows an item. An id that is not listed shows the newest item instead; an empty list shows nothing.
    @discardableResult
    public mutating func show(_ id: String, in ids: [String]) -> String? {
        lastIDs = ids
        let target = ids.contains(id) ? id : ids.first
        return move(to: target)
    }

    public func canStep(_ direction: Direction, in ids: [String]) -> Bool {
        neighbour(of: selectedID, direction, in: ids) != nil
    }

    /// Moves to the item above or below. Does nothing at either end or with no item shown.
    @discardableResult
    public mutating func step(_ direction: Direction, in ids: [String]) -> String? {
        lastIDs = ids
        guard let target = neighbour(of: selectedID, direction, in: ids) else { return nil }
        return move(to: target)
    }

    /// Applies a change of the list. When the shown item is gone, the nearest remaining item takes over,
    /// preferring the one below it; when no items remain nothing is shown, and the first item to arrive
    /// afterwards is shown. An item that arrives or another item that goes never moves the selection.
    @discardableResult
    public mutating func reconcile(with ids: [String]) -> String? {
        defer { lastIDs = ids }
        guard let current = selectedID else {
            return awaitingItem ? move(to: ids.first) : nil
        }
        if ids.contains(current) { return nil }
        guard let position = lastIDs.firstIndex(of: current) else { return move(to: ids.first) }
        let after = lastIDs[(position + 1)...]
        let before = lastIDs[..<position].reversed()
        let remaining = Set(ids)
        let target = (after + before).first(where: remaining.contains) ?? ids.first
        return move(to: target)
    }

    /// Forgets the shown item, for when the window closes.
    public mutating func clear() {
        self = DetailSelection()
    }

    private mutating func move(to id: String?) -> String? {
        awaitingItem = id == nil
        guard id != selectedID else { return nil }
        selectedID = id
        return id
    }

    private func neighbour(of id: String?, _ direction: Direction, in ids: [String]) -> String? {
        guard let id, let position = ids.firstIndex(of: id) else { return nil }
        let target = direction == .previous ? position - 1 : position + 1
        return ids.indices.contains(target) ? ids[target] : nil
    }
}
