/// Peek's pose for what a widget shows: happy while something is unread, resting when everything is
/// read, dozing when there is nothing, and under the dashed arc when the store cannot be read.
public enum PeekMood {
    /// The items widget: follows the unread count of every visible item.
    public static func pose(for snapshot: WidgetSnapshot?) -> PeekShape.Pose {
        guard let snapshot else { return .offline }
        if snapshot.unreadCount > 0 { return .unread }
        return snapshot.items.isEmpty && snapshot.latestVocab == nil ? .quiet : .idle
    }

    /// The vocab widget: follows the word it shows, whatever the other items' read state.
    public static func vocabPose(for snapshot: WidgetSnapshot?) -> PeekShape.Pose {
        guard let snapshot else { return .offline }
        guard let word = snapshot.latestVocab else { return .quiet }
        return word.isRead ? .idle : .unread
    }
}
