import Foundation

/// The frames Sẻ plays for a state, and the pose it rests in afterwards.
public struct SparrowAnimation: Equatable, Sendable {
    public static let framesPerSecond = 30
    /// No animation runs longer than this.
    public static let maxDuration: TimeInterval = 2
    /// How high Sẻ hops when news arrives.
    public static let hopHeight: Double = 2.6

    public let frames: [SparrowPose]

    public var duration: TimeInterval {
        Double(max(frames.count - 1, 0)) / Double(Self.framesPerSecond)
    }

    /// The pose Sẻ holds when nothing is playing.
    public static func restPose(for state: MenuBarIconState, showsBadge: Bool) -> SparrowPose {
        var pose = SparrowPose()
        pose.badgeScale = showsBadge ? 1 : 0
        switch state {
        case .idle:
            break
        case .new, .unread:
            pose.eye = .happy
        case .quiet:
            pose.bodyOffset = 1
            pose.eye = .closed
        case .offline:
            pose.dim = 0.5
            pose.eye = .closed
        case .attention:
            pose.eye = .wide
            pose.bang = 1
        }
        return pose
    }

    /// The animation for a state change: `new` hops twice and chirps, `unread` pops the dot, `quiet`
    /// settles down and floats a "z", `offline` turns to look left and back then dims, `attention` shakes
    /// with a "!", and `idle` blinks once.
    public static func animation(for state: MenuBarIconState, showsBadge: Bool) -> SparrowAnimation {
        let rest = restPose(for: state, showsBadge: showsBadge)
        let keys: [Keyframe]
        switch state {
        case .idle:
            keys = [
                Keyframe(0, rest),
                Keyframe(0.1, rest.with { $0.eye = .closed }),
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
            let awake = rest.with { $0.bodyOffset = 0; $0.eye = .open }
            keys = [
                Keyframe(0, awake),
                Keyframe(0.3, rest),
                Keyframe(0.3, rest.with { $0.zMark = 0 }),
                Keyframe(1.3, rest.with { $0.zMark = 1 }),
                Keyframe(1.31, rest),
            ]
        case .offline:
            let awake = rest.with { $0.dim = 1; $0.eye = .open }
            keys = [
                Keyframe(0, awake),
                Keyframe(0.25, awake.with { $0.mirror = -1 }),
                Keyframe(0.75, awake.with { $0.mirror = -1 }),
                Keyframe(1, awake),
                Keyframe(1.15, awake.with { $0.eye = .closed }),
                Keyframe(1.5, rest),
            ]
        case .attention:
            keys = [
                Keyframe(0, rest.with { $0.bang = 0 }),
                Keyframe(4 / 30, rest.with { $0.tilt = -10 }),
                Keyframe(8 / 30, rest.with { $0.tilt = 9 }),
                Keyframe(13 / 30, rest.with { $0.tilt = -6 }),
                Keyframe(18 / 30, rest.with { $0.tilt = 3 }),
                Keyframe(22 / 30, rest),
            ]
        }
        return SparrowAnimation(frames: sample(keys, ending: rest))
    }

    // MARK: Keyframes

    private struct Keyframe {
        let time: Double
        let pose: SparrowPose
        init(_ time: Double, _ pose: SparrowPose) {
            self.time = time
            self.pose = pose
        }
    }

    /// Two hops with the chirp marks popping out between them, then the unread dot pops and Sẻ rests in
    /// the unread pose. Each part runs on its own timeline; the keyframes sit at every moment any part
    /// changes, so the linear blend between them follows every timeline exactly.
    private static func newKeyframes(rest: SparrowPose) -> [Keyframe] {
        // Peaks sit on frame times (1/30 s), so the full height is drawn.
        let hop: [(Double, Double)] = [
            (0, 0), (5 / 30, -hopHeight), (10 / 30, 0), (14 / 30, 0), (19 / 30, -hopHeight), (24 / 30, 0),
        ]
        let chirp: [(Double, Double)] = [(0, 0), (0.3, 0), (0.4, 1), (0.8, 1), (1.1, 0)]
        let badge: [(Double, Double)] = [(0, 0), (1.1, 0), (1.25, rest.badgeScale * 1.3), (1.4, rest.badgeScale)]
        let times = Set((hop + chirp + badge).map(\.0)).sorted()
        return times.map { time in
            Keyframe(time, rest.with {
                $0.bodyOffset = value(of: hop, at: time)
                $0.chirp = value(of: chirp, at: time)
                $0.badgeScale = value(of: badge, at: time)
            })
        }
    }

    /// The value of a piecewise linear timeline, held flat after its last point.
    private static func value(of track: [(Double, Double)], at time: Double) -> Double {
        guard let last = track.last else { return 0 }
        guard time < last.0 else { return last.1 }
        for (start, end) in zip(track, track.dropFirst()) where time <= end.0 {
            let span = end.0 - start.0
            return span > 0 ? start.1 + (end.1 - start.1) * (time - start.0) / span : end.1
        }
        return last.1
    }

    /// Samples the keyframes at 30 fps. Numbers blend linearly; the eye style holds the earlier
    /// keyframe's value. The last frame is exactly `ending`.
    private static func sample(_ keys: [Keyframe], ending: SparrowPose) -> [SparrowPose] {
        let end = keys.last?.time ?? 0
        let count = Int((end * Double(framesPerSecond)).rounded()) + 1
        var frames: [SparrowPose] = []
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

private extension SparrowPose {
    func with(_ change: (inout SparrowPose) -> Void) -> SparrowPose {
        var copy = self
        change(&copy)
        return copy
    }
}
