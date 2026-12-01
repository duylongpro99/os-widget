import AppKit
import OSWidgetKit

/// Draws a `PeekPose` as an 18 pt template image, so the menu bar tints it for light and dark.
///
/// The geometry is the 24 × 24 grid of `PeekShape`, drawn as outlines only. Images are made lazily by a
/// drawing handler and cached per pose, since each state replays the same few frames.
@MainActor
final class PeekIconRenderer {
    static let pointSize: CGFloat = 18

    private var cache: [PeekPose: NSImage] = [:]

    func image(for pose: PeekPose, accessibilityDescription: String) -> NSImage {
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

    private static let lineWidth = PeekGeometry.lineWidth

    private static func draw(_ pose: PeekPose, in context: CGContext, size: CGSize) {
        context.saveGState()
        defer { context.restoreGState() }
        let scale = min(size.width, size.height) / 24
        context.scaleBy(x: scale, y: scale)
        context.setStrokeColor(NSColor.black.cgColor)
        context.setFillColor(NSColor.black.cgColor)
        context.setLineWidth(lineWidth)
        context.setLineCap(.round)
        context.setLineJoin(.round)

        drawHead(pose, in: context)

        // Ground line and hands.
        stroke(context) { $0.move(to: CGPoint(x: 1.5, y: 20)); $0.addLine(to: CGPoint(x: 22.5, y: 20)) }
        for centreX in [3.5, 20.5] as [CGFloat] {
            stroke(context) {
                $0.addArc(center: CGPoint(x: centreX, y: 20), radius: 1.3, startAngle: .pi, endAngle: 2 * .pi, clockwise: false)
            }
        }

        if pose.bang > 0 { drawBang(pose.bang, in: context) }
        if let progress = pose.zMark { drawZ(progress: progress, in: context) }
        if pose.dashedArc { drawDashedArc(in: context) }
        if pose.badgeScale > 0 { drawBadge(pose, in: context) }
    }

    private static func drawHead(_ pose: PeekPose, in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        context.clip(to: CGRect(x: -2, y: -4, width: 28, height: 24))
        // The head shakes around the ground line, then slides up or down.
        context.translateBy(x: 12, y: 20)
        context.rotate(by: pose.tilt * .pi / 180)
        context.translateBy(x: -12, y: -20 + pose.headOffset)

        stroke(context) {
            $0.move(to: CGPoint(x: 5, y: 27))
            $0.addLine(to: CGPoint(x: 5, y: 20))
            $0.addArc(center: CGPoint(x: 12, y: 20), radius: 7, startAngle: .pi, endAngle: 2 * .pi, clockwise: false)
            $0.addLine(to: CGPoint(x: 19, y: 27))
        }
        drawEyes(pose, in: context)

        if let angle = pose.waveAngle {
            context.saveGState()
            context.translateBy(x: 19, y: 16.5)
            context.rotate(by: angle * .pi / 180)
            stroke(context) { $0.move(to: .zero); $0.addLine(to: CGPoint(x: 3, y: -3.2)) }
            context.restoreGState()
        }
    }

    private static func drawEyes(_ pose: PeekPose, in context: CGContext) {
        let shift = CGFloat(pose.lookOffset)
        switch pose.eyes {
        case .open:
            dot(context, x: 9.5 + shift, y: 16.4, radius: 1.1)
            dot(context, x: 14.5 + shift, y: 16.4, radius: 1.1)
        case .wide:
            dot(context, x: 9.5 + shift, y: 15.7, radius: 1.5)
            dot(context, x: 14.5 + shift, y: 15.7, radius: 1.5)
        case .happy:
            stroke(context) {
                for startX in [8.4, 13.4] as [CGFloat] {
                    $0.move(to: CGPoint(x: startX + shift, y: 16.8))
                    $0.addQuadCurve(to: CGPoint(x: startX + 2.2 + shift, y: 16.8), control: CGPoint(x: startX + 1.1 + shift, y: 15.3))
                }
            }
        case .closed:
            stroke(context) {
                for startX in [8.4, 13.4] as [CGFloat] {
                    $0.move(to: CGPoint(x: startX + shift, y: 16.4))
                    $0.addLine(to: CGPoint(x: startX + 2.2 + shift, y: 16.4))
                }
            }
        case .crossed:
            stroke(context) {
                for centreX in [9.5, 14.5] as [CGFloat] {
                    let x = centreX + shift
                    $0.move(to: CGPoint(x: x - 1.2, y: 15.2)); $0.addLine(to: CGPoint(x: x + 1.2, y: 17.6))
                    $0.move(to: CGPoint(x: x + 1.2, y: 15.2)); $0.addLine(to: CGPoint(x: x - 1.2, y: 17.6))
                }
            }
        }
    }

    private static func drawBang(_ amount: Double, in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: 21, y: 7.4)
        context.scaleBy(x: amount, y: amount)
        context.translateBy(x: -21, y: -7.4)
        context.setAlpha(min(amount, 1))
        stroke(context) { $0.move(to: CGPoint(x: 21, y: 1.6)); $0.addLine(to: CGPoint(x: 21, y: 5)) }
        dot(context, x: 21, y: 7.4, radius: 0.95)
    }

    /// The "z" drifts up and to the right while it fades in and out.
    private static func drawZ(progress: Double, in context: CGContext) {
        let t = CGFloat(min(max(progress, 0), 1))
        let alpha = t < 0.3 ? t / 0.3 : (t < 0.8 ? 1 : max(0, 1 - (t - 0.8) / 0.2))
        context.saveGState()
        defer { context.restoreGState() }
        context.setAlpha(alpha)
        context.translateBy(x: -2 + 3 * t, y: 3 - 5 * t)
        stroke(context) {
            $0.move(to: CGPoint(x: 18.6, y: 2.4))
            $0.addLine(to: CGPoint(x: 21.8, y: 2.4))
            $0.addLine(to: CGPoint(x: 18.6, y: 6.2))
            $0.addLine(to: CGPoint(x: 21.8, y: 6.2))
        }
    }

    /// Arc of radius 8 through (6.5, 4.5) and (17.5, 4.5), bulging upwards.
    private static func drawDashedArc(in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        context.setLineDash(phase: 0, lengths: [3, 2.6])
        let angles = PeekGeometry.arcAngles
        stroke(context) {
            $0.addArc(
                center: PeekGeometry.arcCentre, radius: PeekGeometry.arcRadius,
                startAngle: angles.start, endAngle: angles.end,
                clockwise: false
            )
        }
    }

    /// A dot with a clear ring around it, cut out of whatever is behind it.
    private static func drawBadge(_ pose: PeekPose, in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        let centre = PeekGeometry.badgeCentre(for: pose)
        let radius = PeekGeometry.badgeRadius * CGFloat(pose.badgeScale)
        let clear = PeekGeometry.clearRadius(badgeScale: pose.badgeScale)
        context.setBlendMode(.clear)
        context.fillEllipse(in: CGRect(x: centre.x - clear, y: centre.y - clear, width: clear * 2, height: clear * 2))
        context.setBlendMode(.normal)
        context.fillEllipse(in: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
    }

    // MARK: Helpers

    private static func stroke(_ context: CGContext, _ build: (CGMutablePath) -> Void) {
        let path = CGMutablePath()
        build(path)
        context.addPath(path)
        context.strokePath()
    }

    private static func dot(_ context: CGContext, x: CGFloat, y: CGFloat, radius: CGFloat) {
        context.fillEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }
}
