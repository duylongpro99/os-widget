import AppKit
import OSWidgetKit

/// Draws a `SparrowPose` as a 22 pt template image, so the menu bar tints Sẻ for light and dark.
///
/// The bird is filled solid with its eye and wing cut out, from the 24 × 24 grid of `SparrowGeometry`.
/// Images are made lazily by a drawing handler and cached per pose, since each state replays the same few
/// frames.
@MainActor
final class SparrowIconRenderer {
    /// 22 pt, larger than the 18 pt of the earlier icon, and never taller than the menu bar.
    static var pointSize: CGFloat { min(22, NSStatusBar.system.thickness) }

    private var cache: [SparrowPose: NSImage] = [:]

    func image(for pose: SparrowPose, accessibilityDescription: String) -> NSImage {
        let image: NSImage
        if let cached = cache[pose] {
            image = cached
        } else {
            image = NSImage(size: NSSize(width: Self.pointSize, height: Self.pointSize), flipped: true) { rect in
                guard let context = NSGraphicsContext.current?.cgContext else { return false }
                Self.draw(pose, in: context, size: rect.size)
                return true
            }
            image.isTemplate = true
            cache[pose] = image
        }
        // Copies share the cached drawing; only the description differs per call.
        guard let copy = image.copy() as? NSImage else { return image }
        copy.isTemplate = true
        copy.accessibilityDescription = accessibilityDescription
        return copy
    }

    // MARK: Drawing

    /// Draws a pose in black into a y-down context of the given size. The order matters: `.clear` only
    /// cuts what is already drawn, so the bird is filled, then cut, then the marks and the dot go on top.
    static func draw(_ pose: SparrowPose, in context: CGContext, size: CGSize) {
        context.saveGState()
        defer { context.restoreGState() }
        let scale = min(size.width, size.height) / 24
        context.scaleBy(x: scale, y: scale)
        context.setFillColor(NSColor.black.cgColor)

        // The bird is dimmed as one layer, so the overlapping body, beak and tail stay one even shade.
        context.setAlpha(CGFloat(pose.dim))
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        context.setAlpha(1)
        fill(SparrowGeometry.silhouette(for: pose), in: context)
        context.setBlendMode(.clear)
        fill(SparrowGeometry.cutouts(for: pose), in: context)
        context.setBlendMode(.normal)
        context.endTransparencyLayer()
        context.setAlpha(1)

        for mark in SparrowGeometry.marks(for: pose) {
            context.setAlpha(mark.alpha)
            fill([mark.path], in: context)
        }
        context.setAlpha(1)

        if pose.badgeScale > 0 {
            context.setBlendMode(.clear)
            fill([SparrowGeometry.badgeClearing(for: pose)], in: context)
            context.setBlendMode(.normal)
            fill([SparrowGeometry.badge(for: pose)], in: context)
        }
    }

    private static func fill(_ paths: [CGPath], in context: CGContext) {
        for path in paths {
            context.addPath(path)
            context.fillPath()
        }
    }
}
