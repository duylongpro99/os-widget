import CoreGraphics
import Foundation

/// A defence against a lost `com.apple.screenIsUnlocked` notice, which would leave the active-use count
/// paused for good. On each tick while the screen lock is the only reason the count is paused, the runner
/// reads the session's lock state; once two ticks in a row read it as not locked, the lock pause ends as if
/// the notice had come. Two readings, not one, so a tick that runs between the lock notice and the session
/// state catching up cannot end a lock that has just begun.
public struct LockFallback: Sendable, Equatable {
    /// Unlocked readings in a row needed to resume.
    public static let readingsToResume = 2

    private var unlockedReadings = 0

    public init() {}

    /// Feeds one tick. `onlyLockPauses` is whether `screenLocked` is the only pause reason left;
    /// `screenLocked` is the session's lock state, `nil` when it could not be read. Returns `true` when
    /// the lock pause should end now.
    public mutating func check(onlyLockPauses: Bool, screenLocked: Bool?) -> Bool {
        guard onlyLockPauses, screenLocked == false else {
            unlockedReadings = 0
            return false
        }
        unlockedReadings += 1
        guard unlockedReadings >= Self.readingsToResume else { return false }
        unlockedReadings = 0
        return true
    }

    /// The lock state in a session dictionary from `CGSessionCopyCurrentDictionary`, or `nil` when there is
    /// no dictionary. The lock flag is missing while unlocked. A session that is not on the console, such as
    /// one another user switched away from, counts as locked: nobody is using it.
    public static func screenLocked(inSession session: [String: Any]?) -> Bool? {
        guard let session else { return nil }
        let locked = (session["CGSSessionScreenIsLocked"] as? NSNumber)?.boolValue ?? false
        let onConsole = (session[kCGSessionOnConsoleKey as String] as? NSNumber)?.boolValue ?? true
        return locked || !onConsole
    }

    /// The lock state of this login session. Readable inside App Sandbox with no prompt; `nil` when the
    /// session dictionary is not available.
    public static func sessionScreenLocked() -> Bool? {
        screenLocked(inSession: CGSessionCopyCurrentDictionary() as? [String: Any])
    }
}
