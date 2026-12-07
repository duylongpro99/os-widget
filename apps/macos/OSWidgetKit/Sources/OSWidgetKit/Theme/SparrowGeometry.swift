import CoreGraphics
import Foundation

/// Sẻ's drawing on the 24 × 24 design grid (y down), shared by the menu bar renderer, `SparrowShape` and
/// the app icon script, so the bird is drawn in one place.
///
/// Every path is ready to fill: lines come back already outlined at their stroke width. A pose is drawn by
/// filling `silhouette(for:)`, cutting `cutouts(for:)` out of it, then filling `marks(for:)` and the dot.
public enum SparrowGeometry {
    // MARK: Bird

    public static let bodyCentre = CGPoint(x: 11, y: 13.5)
    public static let bodyRadius: CGFloat = 6.6
    public static let beak = [CGPoint(x: 17.2, y: 10.4), CGPoint(x: 21.1, y: 11.7), CGPoint(x: 17.5, y: 13.6)]
    public static let tail = [CGPoint(x: 5.2, y: 15.8), CGPoint(x: 1.8, y: 14.9), CGPoint(x: 3.3, y: 18.3)]
    public static let feet = [
        (CGPoint(x: 9.6, y: 20.1), CGPoint(x: 9.6, y: 22)),
        (CGPoint(x: 12.6, y: 20.1), CGPoint(x: 12.6, y: 22)),
    ]
    /// The point the bird tilts around: between its feet, on the ground.
    public static let feetPivot = CGPoint(x: 11, y: 22)
    /// Width of the feet, the wing cut, and the chirp marks.
    public static let lineWidth: CGFloat = 1.4
    /// Width of the happy and closed eye cuts.
    public static let eyeLineWidth: CGFloat = 1.5

    // MARK: Unread dot

    /// The dot stays at the top left in every state, clear of the "!", the "z" and the chirp marks, and
    /// far enough from the body that its ring misses the head even at the far left of the attention shake.
    public static let badgeCentre = CGPoint(x: 4.2, y: 4.4)
    /// Radius of the unread dot at full size.
    public static let badgeRadius: CGFloat = 2.6
    /// Width of the clear ring around the dot.
    public static let badgeRing: CGFloat = 1.3

    /// Radius of the area cleared around the dot, for the dot's current scale. It grows with the dot up to
    /// full size and no further, so a popping dot narrows its ring instead of cutting into the body.
    public static func clearRadius(badgeScale: Double) -> CGFloat {
        badgeRadius * CGFloat(min(badgeScale, 1)) + badgeRing
    }

    /// The dot at its current scale.
    public static func badge(for pose: SparrowPose) -> CGPath {
        circle(badgeCentre, radius: badgeRadius * CGFloat(pose.badgeScale))
    }

    /// The clear ring around the dot, to be cut out before the dot is filled.
    public static func badgeClearing(for pose: SparrowPose) -> CGPath {
        circle(badgeCentre, radius: clearRadius(badgeScale: pose.badgeScale))
    }

    // MARK: Pose transforms

    /// Moves a point of the bird for a pose: mirrored around the body's centre line, tilted around the
    /// feet, then shifted up or down.
    public static func birdTransform(for pose: SparrowPose, offset: Double? = nil) -> CGAffineTransform {
        // A bird squashed to nothing would make degenerate paths; keep a sliver while it turns.
        let mirror = pose.mirror < 0 ? min(pose.mirror, -0.08) : max(pose.mirror, 0.08)
        let angle = CGFloat(pose.tilt * .pi / 180)
        return CGAffineTransform(translationX: -bodyCentre.x, y: 0)
            .concatenating(CGAffineTransform(scaleX: CGFloat(mirror), y: 1))
            .concatenating(CGAffineTransform(translationX: bodyCentre.x, y: 0))
            .concatenating(CGAffineTransform(translationX: -feetPivot.x, y: -feetPivot.y))
            .concatenating(CGAffineTransform(rotationAngle: angle))
            .concatenating(CGAffineTransform(translationX: feetPivot.x, y: feetPivot.y + CGFloat(offset ?? pose.bodyOffset)))
    }

    /// The feet leave the ground when Sẻ hops, but stay put when it settles down: the body then sinks
    /// over them, as the bird crouches.
    private static func feetTransform(for pose: SparrowPose) -> CGAffineTransform {
        birdTransform(for: pose, offset: min(pose.bodyOffset, 0))
    }

    // MARK: Paths

    /// The solid parts of the bird, in this order: body, beak, tail and, unless left out for tiny sizes,
    /// feet.
    public static func silhouette(for pose: SparrowPose, feet showsFeet: Bool = true) -> [CGPath] {
        let transform = birdTransform(for: pose)
        let feetTransform = feetTransform(for: pose)
        let body = transformed(circle(bodyCentre, radius: bodyRadius), transform)
        let feetPath = CGMutablePath()
        for (start, end) in feet {
            feetPath.move(to: start, transform: feetTransform)
            feetPath.addLine(to: end, transform: feetTransform)
        }
        let parts = [body, polygon(beak, transform), polygon(tail, transform)]
        return showsFeet ? parts + [outline(feetPath, width: lineWidth)] : parts
    }

    /// The parts cut out of the silhouette so the background shows through: the eye and the wing. Tiny
    /// sizes pass a wider wing so the cut stays visible.
    public static func cutouts(for pose: SparrowPose, wingWidth: CGFloat = lineWidth) -> [CGPath] {
        let transform = birdTransform(for: pose)
        let eye: CGPath
        switch pose.eye {
        case .open:
            eye = transformed(circle(CGPoint(x: 14, y: 11.3), radius: 1.15), transform)
        case .wide:
            eye = transformed(circle(CGPoint(x: 14, y: 11.2), radius: 1.6), transform)
        case .happy:
            let curve = CGMutablePath()
            curve.move(to: CGPoint(x: 12.9, y: 11.7), transform: transform)
            curve.addQuadCurve(to: CGPoint(x: 15.1, y: 11.7), control: CGPoint(x: 14, y: 10.3), transform: transform)
            eye = outline(curve, width: eyeLineWidth)
        case .closed:
            let line = CGMutablePath()
            line.move(to: CGPoint(x: 12.9, y: 11.5), transform: transform)
            line.addLine(to: CGPoint(x: 15.1, y: 11.5), transform: transform)
            eye = outline(line, width: eyeLineWidth)
        }
        let wing = CGMutablePath()
        wing.move(to: CGPoint(x: 6.8, y: 13.4), transform: transform)
        wing.addQuadCurve(to: CGPoint(x: 13.2, y: 15.7), control: CGPoint(x: 9.1, y: 17), transform: transform)
        return [eye, outline(wing, width: wingWidth)]
    }

    /// A mark drawn around the bird, with the strength it shows at.
    public struct Mark {
        public let path: CGPath
        public let alpha: CGFloat
    }

    /// The chirp marks beside the beak, the floating "z" and the "!", for the parts the pose shows. The
    /// chirp marks move with the bird; the "z" and the "!" stay put at the top right.
    public static func marks(for pose: SparrowPose) -> [Mark] {
        var marks: [Mark] = []
        if pose.chirp > 0 {
            let amount = CGFloat(min(pose.chirp, 1))
            let centre = CGPoint(x: 21.4, y: 7.3)
            let grow = CGAffineTransform(translationX: -centre.x, y: -centre.y)
                .concatenating(CGAffineTransform(scaleX: amount, y: amount))
                .concatenating(CGAffineTransform(translationX: centre.x, y: centre.y))
                .concatenating(birdTransform(for: pose))
            let lines = CGMutablePath()
            lines.move(to: CGPoint(x: 19.6, y: 7), transform: grow)
            lines.addLine(to: CGPoint(x: 20.9, y: 5.4), transform: grow)
            lines.move(to: CGPoint(x: 21.3, y: 9.2), transform: grow)
            lines.addLine(to: CGPoint(x: 23.2, y: 8.7), transform: grow)
            marks.append(Mark(path: outline(lines, width: lineWidth), alpha: amount))
        }
        if let progress = pose.zMark {
            // The "z" drifts up and to the right into place while it fades in, then fades out.
            let t = CGFloat(min(max(progress, 0), 1))
            let alpha = t < 0.3 ? t / 0.3 : (t < 0.8 ? 1 : max(0, 1 - (t - 0.8) / 0.2))
            let drift = CGAffineTransform(translationX: -2 + 2 * t, y: 3 - 3 * t)
            let zed = CGMutablePath()
            zed.move(to: CGPoint(x: 17, y: 2.2), transform: drift)
            zed.addLine(to: CGPoint(x: 20, y: 2.2), transform: drift)
            zed.addLine(to: CGPoint(x: 17, y: 5.6), transform: drift)
            zed.addLine(to: CGPoint(x: 20, y: 5.6), transform: drift)
            marks.append(Mark(path: outline(zed, width: 1.5), alpha: alpha))
        }
        if pose.bang > 0 {
            let amount = CGFloat(pose.bang)
            let dot = CGPoint(x: 20.8, y: 8.2)
            let grow = CGAffineTransform(translationX: -dot.x, y: -dot.y)
                .concatenating(CGAffineTransform(scaleX: amount, y: amount))
                .concatenating(CGAffineTransform(translationX: dot.x, y: dot.y))
            let bar = CGMutablePath()
            bar.move(to: CGPoint(x: 20.8, y: 1.2), transform: grow)
            bar.addLine(to: CGPoint(x: 20.8, y: 5.4), transform: grow)
            let bang = CGMutablePath()
            bang.addPath(outline(bar, width: 2.1 * amount))
            bang.addPath(transformed(circle(dot, radius: 1.05), grow))
            marks.append(Mark(path: bang, alpha: min(amount, 1)))
        }
        return marks
    }

    // MARK: Helpers

    private static func circle(_ centre: CGPoint, radius: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2), transform: nil)
    }

    private static func polygon(_ points: [CGPoint], _ transform: CGAffineTransform) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: points, transform: transform)
        path.closeSubpath()
        return path
    }

    private static func transformed(_ path: CGPath, _ transform: CGAffineTransform) -> CGPath {
        var transform = transform
        return path.copy(using: &transform) ?? path
    }

    private static func outline(_ path: CGPath, width: CGFloat) -> CGPath {
        path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 10)
    }
}
