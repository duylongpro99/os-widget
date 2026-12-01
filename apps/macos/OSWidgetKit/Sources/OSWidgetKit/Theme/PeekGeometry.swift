import CoreGraphics
import Foundation

/// The arc and badge geometry shared by the menu bar renderer and `PeekShape`, on the 24 × 24 design grid.
public enum PeekGeometry {
    /// Radius of the dashed offline arc.
    public static let arcRadius: CGFloat = 8
    /// Where the dashed arc starts and ends, on a horizontal line above the head.
    public static let arcStart = CGPoint(x: 6.5, y: 4.5)
    public static let arcEnd = CGPoint(x: 17.5, y: 4.5)
    /// Stroke width of every Peek line.
    public static let lineWidth: CGFloat = 1.8
    /// Radius of the unread dot at full size.
    public static let badgeRadius: CGFloat = 3
    /// Width of the clear ring around the dot.
    public static let badgeRing: CGFloat = 1

    /// Centre of the arc's circle: the arc bulges upwards, so the centre lies below its ends.
    public static var arcCentre: CGPoint {
        let halfChord = (arcEnd.x - arcStart.x) / 2
        return CGPoint(
            x: (arcStart.x + arcEnd.x) / 2,
            y: arcStart.y + (arcRadius * arcRadius - halfChord * halfChord).squareRoot()
        )
    }

    /// Start and end angles of the arc, in radians, for a counter-clockwise path in a y-down space.
    public static var arcAngles: (start: Double, end: Double) {
        let centre = arcCentre
        return (
            atan2(Double(arcStart.y - centre.y), Double(arcStart.x - centre.x)),
            atan2(Double(arcEnd.y - centre.y), Double(arcEnd.x - centre.x))
        )
    }

    /// Where the unread dot sits for a pose. The offline pose keeps it low on the right beside the head,
    /// clear of the dashed arc; the other states keep it at the top corners.
    public static func badgeCentre(for pose: PeekPose) -> CGPoint {
        if pose.dashedArc { return CGPoint(x: 20.5, y: 10.5) }
        return CGPoint(x: pose.badgeLeading ? 4 : 20, y: 6)
    }

    /// Radius of the area cleared around the dot, for the dot's current scale.
    public static func clearRadius(badgeScale: Double) -> CGFloat {
        badgeRadius * CGFloat(badgeScale) + badgeRing
    }
}
