import CoreGraphics
import Foundation
import Testing
@testable import OSWidgetKit

@Suite("Peek geometry")
struct PeekGeometryTests {
    private func arcSamples(step: CGFloat = 0.25) -> [CGPoint] {
        let centre = PeekGeometry.arcCentre
        let angles = PeekGeometry.arcAngles
        let count = Int((CGFloat(angles.end - angles.start) * PeekGeometry.arcRadius / step).rounded(.up))
        return (0...count).map { index in
            let angle = angles.start + (angles.end - angles.start) * Double(index) / Double(count)
            return CGPoint(
                x: centre.x + PeekGeometry.arcRadius * CGFloat(cos(angle)),
                y: centre.y + PeekGeometry.arcRadius * CGFloat(sin(angle))
            )
        }
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
    }

    @Test("the arc runs through its two end points")
    func arcEndPoints() {
        let samples = arcSamples()
        #expect(distance(samples.first!, PeekGeometry.arcStart) < 0.01)
        #expect(distance(samples.last!, PeekGeometry.arcEnd) < 0.01)
    }

    @Test("offline with the badge keeps every arc point out of the badge's clear ring")
    func offlineBadgeLeavesArcWhole() {
        let pose = PeekAnimation.restPose(for: .offline, showsBadge: true)
        let centre = PeekGeometry.badgeCentre(for: pose)
        let limit = PeekGeometry.clearRadius(badgeScale: pose.badgeScale) + PeekGeometry.lineWidth / 2
        for point in arcSamples() {
            #expect(distance(point, centre) >= limit, "arc point \(point) is cut by the badge ring")
        }
    }

    @Test("offline badge clears the head outline and the right hand")
    func offlineBadgeLeavesHeadWhole() {
        let pose = PeekAnimation.restPose(for: .offline, showsBadge: true)
        let centre = PeekGeometry.badgeCentre(for: pose)
        let limit = PeekGeometry.clearRadius(badgeScale: pose.badgeScale) + PeekGeometry.lineWidth / 2
        // Head: a half circle of radius 7 around (12, 20), with straight sides below the ground line.
        let headDistance = distance(centre, CGPoint(x: 12, y: 20)) - 7
        #expect(headDistance >= limit)
        // Right hand: a half circle of radius 1.3 around (20.5, 20).
        #expect(distance(centre, CGPoint(x: 20.5, y: 20)) - 1.3 >= limit)
        // The badge stays inside the 24 × 24 grid.
        #expect(centre.x + PeekGeometry.badgeRadius <= 24)
    }

    @Test("other states keep their badge positions")
    func otherBadgeCentresUnchanged() {
        let expected: [(MenuBarIconState, CGPoint)] = [
            (.unread, CGPoint(x: 20, y: 6)),
            (.new, CGPoint(x: 20, y: 6)),
            (.idle, CGPoint(x: 20, y: 6)),
            (.quiet, CGPoint(x: 4, y: 6)),
            (.attention, CGPoint(x: 4, y: 6)),
        ]
        for (state, point) in expected {
            let pose = PeekAnimation.restPose(for: state, showsBadge: true)
            #expect(PeekGeometry.badgeCentre(for: pose) == point, "\(state)")
        }
    }
}
