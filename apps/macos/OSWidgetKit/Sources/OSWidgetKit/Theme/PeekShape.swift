import SwiftUI

/// Peek, the What's up mascot: a round face peeking over a ground line with two little hands resting on
/// it. Drawn in colour for the popup, the list, the window and the widget; the menu bar has its own
/// template renderer.
///
/// Geometry follows the approved 24 × 24 design and scales to fit the view, keeping its aspect ratio.
public struct PeekShape: View {
    /// What Peek is doing, one per menu bar state.
    public enum Pose: CaseIterable, Hashable, Sendable {
        /// Eyes open, resting.
        case idle
        /// Risen higher with big eyes, waving, with an exclamation mark.
        case new
        /// Happy curved eyes.
        case unread
        /// Sunk lower with a floating "z".
        case quiet
        /// Eyes open under a dashed arc.
        case offline
        /// Wide eyes with an exclamation mark.
        case attention
    }

    /// How the face is filled.
    public enum FaceStyle: Hashable, Sendable {
        case white
        /// A diagonal gradient through the palette's light stops.
        case gradient(Palette)
    }

    private let pose: Pose
    private let faceStyle: FaceStyle

    @Environment(\.colorScheme) private var colorScheme

    public init(pose: Pose = .unread, faceStyle: FaceStyle = .white) {
        self.pose = pose
        self.faceStyle = faceStyle
    }

    public var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 24
            context.translateBy(x: (size.width - 24 * scale) / 2, y: (size.height - 24 * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            draw(in: context)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    // MARK: Drawing

    /// The face outline and eyes are always dark, like the design; the ground line and the marks
    /// around Peek use the ink of the current appearance.
    private static let faceInk = Palette.ink(dark: false).color
    private static let stroke = StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round)

    private var ink: Color { Palette.ink(for: colorScheme).color }

    private var faceFill: GraphicsContext.Shading {
        switch faceStyle {
        case .white:
            .color(.white)
        case .gradient(let palette):
            .linearGradient(
                Gradient(colors: palette.lightStops.map(\.color)),
                startPoint: CGPoint(x: 5, y: 13),
                endPoint: CGPoint(x: 19, y: 27)
            )
        }
    }

    private var headOffset: CGFloat {
        switch pose {
        case .new: -3.5
        case .quiet: 4.5
        default: 0
        }
    }

    private func draw(in context: GraphicsContext) {
        context.drawLayer { layer in
            layer.clip(to: Path(CGRect(x: -2, y: -4, width: 28, height: 24)))
            layer.translateBy(x: 0, y: headOffset)
            var head = Path()
            head.move(to: CGPoint(x: 5, y: 27))
            head.addLine(to: CGPoint(x: 5, y: 20))
            head.addArc(center: CGPoint(x: 12, y: 20), radius: 7, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            head.addLine(to: CGPoint(x: 19, y: 27))
            layer.fill(head, with: faceFill)
            layer.stroke(head, with: .color(Self.faceInk), style: Self.stroke)
            drawEyes(in: layer)
            if pose == .new {
                layer.stroke(line(from: CGPoint(x: 19, y: 16.5), to: CGPoint(x: 22, y: 13.3)), with: .color(Self.faceInk), style: Self.stroke)
            }
        }

        context.stroke(line(from: CGPoint(x: 1.5, y: 20), to: CGPoint(x: 22.5, y: 20)), with: .color(ink.opacity(0.45)), style: Self.stroke)

        for centreX in [3.5, 20.5] {
            var hand = Path()
            hand.addArc(center: CGPoint(x: centreX, y: 20), radius: 1.3, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            context.fill(hand, with: faceFill)
            context.stroke(hand, with: .color(Self.faceInk), style: Self.stroke)
        }

        drawMarks(in: context)
    }

    private func drawEyes(in context: GraphicsContext) {
        switch pose {
        case .idle, .quiet, .offline:
            dot(in: context, x: 9.5, y: 16.4, radius: 1.1)
            dot(in: context, x: 14.5, y: 16.4, radius: 1.1)
        case .new:
            dot(in: context, x: 9.5, y: 15.6, radius: 1.5)
            dot(in: context, x: 14.5, y: 15.6, radius: 1.5)
        case .attention:
            dot(in: context, x: 9.5, y: 15.8, radius: 1.6)
            dot(in: context, x: 14.5, y: 15.8, radius: 1.6)
        case .unread:
            var eyes = Path()
            for startX in [8.4, 13.4] {
                eyes.move(to: CGPoint(x: startX, y: 16.8))
                eyes.addQuadCurve(to: CGPoint(x: startX + 2.2, y: 16.8), control: CGPoint(x: startX + 1.1, y: 15.3))
            }
            context.stroke(eyes, with: .color(Self.faceInk), style: Self.stroke)
        }
    }

    /// The exclamation mark, the "z" and the dashed arc drawn around Peek.
    private func drawMarks(in context: GraphicsContext) {
        switch pose {
        case .new, .attention:
            context.stroke(line(from: CGPoint(x: 21, y: 1.6), to: CGPoint(x: 21, y: 5)), with: .color(ink), style: Self.stroke)
            context.fill(Path(ellipseIn: CGRect(x: 21 - 0.95, y: 7.4 - 0.95, width: 1.9, height: 1.9)), with: .color(ink))
        case .quiet:
            var zed = Path()
            zed.move(to: CGPoint(x: 18.6, y: 2.4))
            zed.addLine(to: CGPoint(x: 21.8, y: 2.4))
            zed.addLine(to: CGPoint(x: 18.6, y: 6.2))
            zed.addLine(to: CGPoint(x: 21.8, y: 6.2))
            context.stroke(zed, with: .color(ink), style: Self.stroke)
        case .offline:
            // Arc of radius 8 through (6.5, 4.5) and (17.5, 4.5), bulging upwards.
            let centre = CGPoint(x: 12, y: 4.5 + (64 - 30.25).squareRoot())
            let start = Angle(radians: atan2(4.5 - centre.y, 6.5 - centre.x))
            let end = Angle(radians: atan2(4.5 - centre.y, 17.5 - centre.x))
            var arc = Path()
            arc.addArc(center: centre, radius: 8, startAngle: start, endAngle: end, clockwise: false)
            var dashed = Self.stroke
            dashed.dash = [3, 2.6]
            context.stroke(arc, with: .color(ink), style: dashed)
        case .idle, .unread:
            break
        }
    }

    private func dot(in context: GraphicsContext, x: CGFloat, y: CGFloat, radius: CGFloat) {
        context.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)), with: .color(Self.faceInk))
    }

    private func line(from start: CGPoint, to end: CGPoint) -> Path {
        var path = Path()
        path.move(to: start)
        path.addLine(to: end)
        return path
    }
}

#Preview("Peek poses") {
    HStack(spacing: 12) {
        ForEach(PeekShape.Pose.allCases, id: \.self) { pose in
            PeekShape(pose: pose, faceStyle: .gradient(.dusty))
                .frame(width: 64, height: 64)
        }
    }
    .padding()
}
