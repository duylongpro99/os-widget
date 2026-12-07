import Foundation

/// One still of Sẻ for the menu bar. Lengths are in the 24 × 24 design grid, angles in degrees.
public struct SparrowPose: Hashable, Sendable {
    public enum Eye: Hashable, Sendable {
        case open, happy, closed, wide
    }

    /// Vertical shift of the whole bird: negative rises, positive sinks.
    public var bodyOffset: Double = 0
    public var eye: Eye = .open
    /// 1 faces right, −1 faces left; values in between squash the bird while it turns.
    public var mirror: Double = 1
    /// Rotation of the bird around its feet.
    public var tilt: Double = 0
    /// How far the two chirp marks beside the beak show, 0 hidden and 1 full.
    public var chirp: Double = 0
    /// Size and opacity of the exclamation mark, 0 hidden and 1 full.
    public var bang: Double = 0
    /// How far the floating "z" has travelled from 0 to 1, or `nil` when it is not shown.
    public var zMark: Double?
    /// Strength of the bird: 1 normal, 0.5 dimmed. The marks and the unread dot keep full strength.
    public var dim: Double = 1
    /// Size of the unread dot: 0 hidden, 1 full, above 1 while it pops.
    public var badgeScale: Double = 0

    public init() {}

    func interpolated(to other: SparrowPose, fraction: Double) -> SparrowPose {
        func mix(_ a: Double, _ b: Double) -> Double { a + (b - a) * fraction }
        var pose = self
        pose.bodyOffset = mix(bodyOffset, other.bodyOffset)
        pose.mirror = mix(mirror, other.mirror)
        pose.tilt = mix(tilt, other.tilt)
        pose.chirp = mix(chirp, other.chirp)
        pose.bang = mix(bang, other.bang)
        pose.dim = mix(dim, other.dim)
        pose.badgeScale = mix(badgeScale, other.badgeScale)
        pose.zMark = switch (zMark, other.zMark) {
        case (let a?, let b?): mix(a, b)
        default: zMark
        }
        return pose
    }
}
