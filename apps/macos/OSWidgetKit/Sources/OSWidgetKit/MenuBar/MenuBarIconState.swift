import Foundation

/// What the menu bar icon says right now. One state maps to one Peek pose and one short animation.
public enum MenuBarIconState: CaseIterable, Hashable, Sendable {
    case idle
    /// Items just arrived (the popup's trigger).
    case new
    /// There are items waiting to be read.
    case unread
    /// Quiet mode is on.
    case quiet
    /// The Mac or the server cannot be reached.
    case offline
    /// The token or the settings need the user.
    case attention

    /// Picks the state by priority: attention (`authFailed`, `notConfigured`), then offline (`offline`,
    /// `serverUnreachable`), new, quiet, unread and idle. A connection or settings problem outranks
    /// everything because it is the one thing the user can act on.
    public static func resolve(
        unreadCount: Int,
        status: SyncStatus?,
        quietMode: Bool,
        isAnnouncing: Bool
    ) -> MenuBarIconState {
        switch status {
        case .authFailed, .notConfigured: return .attention
        case .offline, .serverUnreachable: return .offline
        case .ok, nil: break
        }
        if isAnnouncing { return .new }
        if quietMode { return .quiet }
        if unreadCount > 0 { return .unread }
        return .idle
    }

    /// True whenever there are unread items, so quiet and offline still show the dot.
    public static func showsBadge(unreadCount: Int) -> Bool {
        unreadCount > 0
    }

    /// Whether moving from `previous` to `state` plays an animation. Nothing plays when the state is
    /// unchanged or under Reduce Motion. `new` ends in the unread pose, so settling into `unread` after
    /// it does not play again.
    public static func shouldAnimate(from previous: MenuBarIconState?, to state: MenuBarIconState, reduceMotion: Bool) -> Bool {
        if reduceMotion || previous == state { return false }
        return !(previous == .new && state == .unread)
    }

    /// Whether the animation playing for `playing` runs to its end before the icon moves on to `next`.
    /// Only the `new` greeting does: the sync round that announced the items publishes its status right
    /// after, which settles the state on unread or quiet within milliseconds. A connection or settings
    /// problem still cuts in at once.
    public static func finishesBeforeShowing(_ next: MenuBarIconState, whilePlaying playing: MenuBarIconState) -> Bool {
        playing == .new && next != .attention && next != .offline
    }
}

/// When the idle Peek blinks: once, at a random moment two to three minutes after the last animation.
public enum IdleBlinkSchedule {
    public static let delayRange: ClosedRange<TimeInterval> = 120...180

    public static func nextDelay(using generator: inout some RandomNumberGenerator) -> TimeInterval {
        let fraction = Double(generator.next()) / Double(UInt64.max)
        return delayRange.lowerBound + (delayRange.upperBound - delayRange.lowerBound) * fraction
    }
}
