import Foundation

/// Which items of the list under the menu bar icon show their full content.
///
/// The first visible item (the newest) is always expanded. Any other item expands when the user opens it,
/// and several can be open at once. Every call takes the ids currently shown, newest first, so the newest
/// is always the one in front.
///
/// Each change reports whether the user expanded an item that was collapsed, which is when the view marks
/// it read. Collapsing and the always-open newest item never ask for that.
public struct ListExpansion: Sendable, Equatable {
    /// What a call changed.
    public enum Change: Sendable, Hashable {
        /// A collapsed item is now expanded.
        case expanded
        /// An expanded item is now collapsed.
        case collapsed
        /// Nothing changed: the item is the newest, is already in that state, or is not in the list.
        case none

        /// Expanding a collapsed item marks it read; nothing else does.
        public var marksRead: Bool { self == .expanded }
    }

    /// The ids the user opened. The newest item is not stored; it is expanded by position.
    public private(set) var expandedIDs: Set<String> = []

    public init() {}

    public func isExpanded(_ id: String, in visibleIDs: [String]) -> Bool {
        id == visibleIDs.first || expandedIDs.contains(id)
    }

    /// Opens a collapsed item or closes an open one. The newest item always stays open.
    public mutating func toggle(_ id: String, in visibleIDs: [String]) -> Change {
        guard visibleIDs.contains(id), id != visibleIDs.first else { return .none }
        if expandedIDs.remove(id) != nil { return .collapsed }
        expandedIDs.insert(id)
        return .expanded
    }

    /// Opens an item for a deep link or a "show this item" request.
    public mutating func focus(_ id: String, in visibleIDs: [String]) -> Change {
        guard visibleIDs.contains(id), !isExpanded(id, in: visibleIDs) else { return .none }
        expandedIDs.insert(id)
        return .expanded
    }

    /// Forgets ids that are no longer in the list, so an item that disappears does not come back open.
    public mutating func reconcile(with visibleIDs: [String]) {
        expandedIDs.formIntersection(visibleIDs)
    }

    /// Closes everything the user opened, for when the list closes.
    public mutating func clear() {
        expandedIDs = []
    }
}
