import Foundation

/// One still of Peek for the menu bar. Lengths are in the 24 × 24 design grid, angles in degrees.
public struct PeekPose: Hashable, Sendable {
    public enum Eyes: Hashable, Sendable {
        case open, happy, closed, wide, crossed
    }

    /// Vertical shift of the head: negative rises, positive sinks.
    public var headOffset: Double = 0
    public var eyes: Eyes = .open
    /// Horizontal shift of the eyes.
    public var lookOffset: Double = 0
    /// Angle of the waving hand, or `nil` when it is not shown.
    public var waveAngle: Double?
    /// Rotation of the head around the ground line.
    public var tilt: Double = 0
    /// Size and opacity of the exclamation mark, 0 hidden and 1 full.
    public var bang: Double = 0
    /// How far the floating "z" has travelled from 0 to 1, or `nil` when it is not shown.
    public var zMark: Double?
    /// Dashed arc over the head.
    public var dashedArc = false
    /// Size of the unread dot: 0 hidden, 1 full, above 1 while it pops.
    public var badgeScale: Double = 0
    /// Draws the dot at the top left, clear of the exclamation mark and the floating "z".
    public var badgeLeading = false

    public init() {}

    func interpolated(to other: PeekPose, fraction: Double) -> PeekPose {
        func mix(_ a: Double, _ b: Double) -> Double { a + (b - a) * fraction }
        var pose = self
        pose.headOffset = mix(headOffset, other.headOffset)
        pose.lookOffset = mix(lookOffset, other.lookOffset)
        pose.tilt = mix(tilt, other.tilt)
        pose.bang = mix(bang, other.bang)
        pose.badgeScale = mix(badgeScale, other.badgeScale)
        pose.waveAngle = switch (waveAngle, other.waveAngle) {
        case (let a?, let b?): mix(a, b)
        default: waveAngle
        }
        pose.zMark = switch (zMark, other.zMark) {
        case (let a?, let b?): mix(a, b)
        default: zMark
        }
        return pose
    }
}

/// The frames Peek plays for a state, and the pose it rests in afterwards.
public struct PeekAnimation: Equatable, Sendable {
    public static let framesPerSecond = 30
    /// No animation runs longer than this.
    public static let maxDuration: TimeInterval = 2

    public let frames: [PeekPose]

    public var duration: TimeInterval {
        Double(max(frames.count - 1, 0)) / Double(Self.framesPerSecond)
    }

    /// The pose Peek holds when nothing is playing.
    public static func restPose(for state: MenuBarIconState, showsBadge: Bool) -> PeekPose {
        var pose = PeekPose()
        pose.badgeScale = showsBadge ? 1 : 0
        switch state {
        case .idle:
            break
        case .new, .unread:
            pose.eyes = .happy
        case .quiet:
            pose.headOffset = 4.5
            pose.badgeLeading = true
        case .offline:
            pose.dashedArc = true
        case .attention:
            pose.eyes = .wide
            pose.bang = 1
            pose.badgeLeading = true
        }
        return pose
    }

    /// The animation for a state change: `new` rises and waves three times, `unread` pops the dot,
    /// `quiet` sinks and floats a "z", `offline` looks left and right, `attention` shakes with a "!",
    /// and `idle` blinks once.
    public static func animation(for state: MenuBarIconState, showsBadge: Bool) -> PeekAnimation {
        let rest = restPose(for: state, showsBadge: showsBadge)
        var keys: [Keyframe]
        switch state {
        case .idle:
            keys = [
                Keyframe(0, rest),
                Keyframe(0.1, rest.with { $0.eyes = .closed }),
                Keyframe(0.2, rest),
                Keyframe(0.3, rest),
            ]
        case .new:
            keys = newKeyframes(rest: rest)
        case .unread:
            keys = [
                Keyframe(0, rest.with { $0.badgeScale = 0 }),
                Keyframe(0.1, rest.with { $0.badgeScale = 0 }),
                Keyframe(0.25, rest.with { $0.badgeScale = 1.3 }),
                Keyframe(0.4, rest),
            ]
        case .quiet:
            let sunk = rest
            let risen = rest.with { $0.headOffset = 0 }
            keys = [
                Keyframe(0, risen),
                Keyframe(0.3, sunk),
                Keyframe(0.3, sunk.with { $0.zMark = 0 }),
                Keyframe(1.3, sunk.with { $0.zMark = 1 }),
                Keyframe(1.31, sunk),
            ]
        case .offline:
            keys = [
                Keyframe(0, rest),
                Keyframe(0.4, rest.with { $0.lookOffset = -1.6 }),
                Keyframe(1.1, rest.with { $0.lookOffset = 1.6 }),
                Keyframe(1.5, rest),
            ]
        case .attention:
            keys = [
                Keyframe(0, rest.with { $0.bang = 0 }),
                Keyframe(0.12, rest.with { $0.bang = 1; $0.tilt = -10 }),
                Keyframe(0.28, rest.with { $0.tilt = 9 }),
                Keyframe(0.44, rest.with { $0.tilt = -6 }),
                Keyframe(0.6, rest.with { $0.tilt = 3 }),
                Keyframe(0.72, rest),
            ]
        }
        return PeekAnimation(frames: sample(keys, ending: rest))
    }

    // MARK: Keyframes

    private struct Keyframe {
        let time: Double
        let pose: PeekPose
        init(_ time: Double, _ pose: PeekPose) {
            self.time = time
            self.pose = pose
        }
    }

    /// Three 0.6 s cycles of rising, waving and settling. The head is higher with big eyes while the
    /// "!" shows, then Peek rests in the unread pose.
    private static func newKeyframes(rest: PeekPose) -> [Keyframe] {
        let down = rest.with { $0.eyes = .wide; $0.badgeScale = 0 }
        let up = down.with { $0.headOffset = -3.5; $0.waveAngle = 0 }
        let waved = up.with { $0.waveAngle = -22 }
        var keys: [Keyframe] = []
        for cycle in 0..<3 {
            let start = Double(cycle) * 0.6
            keys.append(Keyframe(start, down))
            keys.append(Keyframe(start + 0.12, up.with { $0.bang = 1 }))
            keys.append(Keyframe(start + 0.24, waved.with { $0.bang = 1 }))
            keys.append(Keyframe(start + 0.36, up.with { $0.bang = 1 }))
            keys.append(Keyframe(start + 0.48, waved.with { $0.bang = 0.5 }))
            keys.append(Keyframe(start + 0.6, down))
        }
        keys.append(Keyframe(1.8, rest))
        return keys
    }

    /// Samples the keyframes at 30 fps. Numbers blend linearly; eye style and flags hold the earlier
    /// keyframe's value. The last frame is exactly `ending`.
    private static func sample(_ keys: [Keyframe], ending: PeekPose) -> [PeekPose] {
        let end = keys.last?.time ?? 0
        let count = Int((end * Double(framesPerSecond)).rounded()) + 1
        var frames: [PeekPose] = []
        var index = 0
        for step in 0..<count {
            let time = Double(step) / Double(framesPerSecond)
            while index + 1 < keys.count - 1, keys[index + 1].time <= time + 1e-9 { index += 1 }
            let from = keys[index]
            let to = keys[min(index + 1, keys.count - 1)]
            let span = to.time - from.time
            let fraction = span > 0 ? min(max((time - from.time) / span, 0), 1) : 1
            frames.append(from.pose.interpolated(to: to.pose, fraction: fraction))
        }
        frames[frames.count - 1] = ending
        return frames
    }
}

private extension PeekPose {
    func with(_ change: (inout PeekPose) -> Void) -> PeekPose {
        var copy = self
        change(&copy)
        return copy
    }
}
