import Foundation

/// What the popup's countdown bar does at a moment, as a description rather than a per-frame value:
/// the view sets the width once per change and lets the render server interpolate a running bar.
public enum CountdownBarMotion: Sendable, Equatable {
    /// Empties linearly from `fromFraction` of the full width to zero over `duration` seconds.
    case running(fromFraction: Double, duration: TimeInterval)
    /// Stands still at `fraction` of the full width: the countdown is paused or has run out.
    case held(fraction: Double)
    /// There is no countdown, so the bar draws nothing.
    case hidden

    public init(_ countdown: PopupCountdown?, at now: Date) {
        guard let countdown else {
            self = .hidden
            return
        }
        let remaining = countdown.remaining(at: now)
        let fraction = min(1, max(0, remaining / countdown.duration))
        if countdown.isPaused || remaining <= 0 {
            self = .held(fraction: fraction)
        } else {
            self = .running(fromFraction: fraction, duration: remaining)
        }
    }
}
