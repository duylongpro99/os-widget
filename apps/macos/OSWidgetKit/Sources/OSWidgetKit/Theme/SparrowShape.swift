import SwiftUI

/// Sẻ, the What's up mascot: a round sparrow drawn as a solid silhouette with its eye and wing cut out, so
/// the background shows through. Drawn in colour for the popup, the list, the window and the widgets; the
/// menu bar draws the same `SparrowGeometry` as a template image.
///
/// The view keeps a square aspect ratio and scales the 24 × 24 design grid to fit.
public struct SparrowShape: View {
    /// What Sẻ is doing, one per menu bar state. Each shows that state's rest pose.
    public enum Pose: CaseIterable, Hashable, Sendable {
        /// Eye open, resting.
        case idle
        /// Happy eye, chirping.
        case new
        /// Happy eye.
        case unread
        /// Settled down with the eye closed.
        case quiet
        /// Dimmed with the eye closed.
        case offline
        /// Wide eye with an exclamation mark.
        case attention
    }

    private let pose: Pose
    private let tint: Color?

    @Environment(\.colorScheme) private var colorScheme

    /// - Parameter tint: the colour of the bird and its marks; by default the ink of the current appearance.
    public init(pose: Pose = .unread, tint: Color? = nil) {
        self.pose = pose
        self.tint = tint
    }

    public var body: some View {
        let sparrow = Self.sparrowPose(for: pose)
        let colour = tint ?? Palette.ink(for: colorScheme).color
        Canvas { context, size in
            let scale = min(size.width, size.height) / 24
            context.translateBy(x: (size.width - 24 * scale) / 2, y: (size.height - 24 * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            Self.draw(sparrow, colour: colour, in: context)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    /// The menu bar rest pose for a colour pose, without the unread dot. `new` keeps its chirp marks so the
    /// greeting reads as news.
    static func sparrowPose(for pose: Pose) -> SparrowPose {
        let state: MenuBarIconState = switch pose {
        case .idle: .idle
        case .new: .new
        case .unread: .unread
        case .quiet: .quiet
        case .offline: .offline
        case .attention: .attention
        }
        var sparrow = SparrowAnimation.restPose(for: state, showsBadge: false)
        if pose == .new { sparrow.chirp = 1 }
        return sparrow
    }

    private static func draw(_ pose: SparrowPose, colour: Color, in context: GraphicsContext) {
        // The layer is dimmed as a whole, so the overlapping body, beak and tail stay one even shade.
        var dimmed = context
        dimmed.opacity = pose.dim
        dimmed.drawLayer { bird in
            for part in SparrowGeometry.silhouette(for: pose) {
                bird.fill(Path(part), with: .color(colour))
            }
            bird.blendMode = .destinationOut
            for cut in SparrowGeometry.cutouts(for: pose) {
                bird.fill(Path(cut), with: .color(.black))
            }
        }
        for mark in SparrowGeometry.marks(for: pose) {
            context.fill(Path(mark.path), with: .color(colour.opacity(mark.alpha)))
        }
    }
}

#Preview("Sẻ poses") {
    VStack(spacing: 0) {
        ForEach([Palette.matcha, .dusty], id: \.self) { palette in
            HStack(spacing: 12) {
                ForEach(SparrowShape.Pose.allCases, id: \.self) { pose in
                    SparrowShape(pose: pose)
                        .frame(width: 64, height: 64)
                }
            }
            .padding()
            .background(LinearGradient(colors: palette.lightStops.map(\.color), startPoint: .topLeading, endPoint: .bottomTrailing))
        }
    }
}
