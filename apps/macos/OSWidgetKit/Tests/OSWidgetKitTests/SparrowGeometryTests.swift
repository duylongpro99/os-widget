import CoreGraphics
import Foundation
import Testing
@testable import OSWidgetKit

@Suite("Sparrow geometry")
struct SparrowGeometryTests {
    private static let grid = CGRect(x: 0, y: 0, width: 24, height: 24)

    /// Points spread over a disc, its rim included.
    private func disc(centre: CGPoint, radius: CGFloat) -> [CGPoint] {
        var points: [CGPoint] = []
        for ring in 0...8 {
            let r = radius * CGFloat(ring) / 8
            for step in 0..<72 {
                let angle = CGFloat(step) * .pi / 36
                points.append(CGPoint(x: centre.x + r * cos(angle), y: centre.y + r * sin(angle)))
            }
        }
        return points
    }

    /// Every frame any animation plays, with and without the dot, plus every rest pose.
    private var everyPose: [SparrowPose] {
        MenuBarIconState.allCases.flatMap { state in
            [false, true].flatMap { badge in
                SparrowAnimation.animation(for: state, showsBadge: badge).frames
                    + [SparrowAnimation.restPose(for: state, showsBadge: badge)]
            }
        }
    }

    @Test("the dot's clear ring misses the body, beak, tail and feet in every frame that shows the dot")
    func badgeRingLeavesTheBirdWhole() {
        // At the top of a hop the body comes within the ring, so the dot waits until Sẻ has landed.
        for pose in everyPose where pose.badgeScale > 0 {
            let ring = disc(centre: SparrowGeometry.badgeCentre, radius: SparrowGeometry.clearRadius(badgeScale: max(pose.badgeScale, 1)))
            for part in SparrowGeometry.silhouette(for: pose) {
                #expect(!ring.contains { part.contains($0) }, "the ring cuts the bird in \(pose)")
            }
        }
    }

    @Test("the dot shows only after the hops have landed")
    func newPopsTheDotAfterHopping() {
        let frames = SparrowAnimation.animation(for: .new, showsBadge: true).frames
        #expect(frames.filter { $0.bodyOffset < -0.01 }.allSatisfy { $0.badgeScale == 0 })
    }

    @Test("the \"!\", the \"z\" and the chirp marks stay clear of the dot, and never show together")
    func marksStayApart() {
        var all = SparrowPose()
        all.chirp = 1
        all.bang = 1
        all.badgeScale = 1.3
        let ring = disc(centre: SparrowGeometry.badgeCentre, radius: SparrowGeometry.clearRadius(badgeScale: all.badgeScale))
        for progress in stride(from: 0.0, through: 1, by: 0.1) {
            all.zMark = progress
            let marks = SparrowGeometry.marks(for: all)
            #expect(marks.count == 3)
            for mark in marks {
                #expect(!ring.contains { mark.path.contains($0) }, "\(mark.path.boundingBoxOfPath) touches the dot")
            }
        }
        // They share the top right, so each frame shows one kind at most.
        for pose in everyPose {
            #expect(SparrowGeometry.marks(for: pose).count <= 1, "\(pose) shows several marks")
        }
    }

    @Test("every part stays inside the 24 × 24 grid in every frame")
    func everythingStaysInTheGrid() {
        let slack: CGFloat = 0.01
        let inside = Self.grid.insetBy(dx: -slack, dy: -slack)
        for pose in everyPose {
            let parts = SparrowGeometry.silhouette(for: pose) + SparrowGeometry.cutouts(for: pose)
                + SparrowGeometry.marks(for: pose).filter { $0.alpha > 0 }.map(\.path)
                + (pose.badgeScale > 0 ? [SparrowGeometry.badge(for: pose)] : [])
            for part in parts {
                #expect(inside.contains(part.boundingBoxOfPath), "\(part.boundingBoxOfPath) leaves the grid in \(pose)")
            }
        }
    }

    @Test("the eye and the wing are cut from inside the body")
    func cutoutsSitInsideTheBody() {
        for state in MenuBarIconState.allCases {
            let pose = SparrowAnimation.restPose(for: state, showsBadge: false)
            let body = SparrowGeometry.silhouette(for: pose)[0]
            for cut in SparrowGeometry.cutouts(for: pose) {
                let box = cut.boundingBoxOfPath
                for corner in [CGPoint(x: box.midX, y: box.minY), CGPoint(x: box.midX, y: box.maxY), CGPoint(x: box.minX, y: box.midY), CGPoint(x: box.maxX, y: box.midY)] {
                    #expect(body.contains(corner), "\(state) cut \(box) leaves the body")
                }
            }
        }
    }

    @Test("turning around faces the beak the other way")
    func mirrorFlipsTheBeak() {
        var left = SparrowPose()
        left.mirror = -1
        let beakRight = SparrowGeometry.silhouette(for: SparrowPose())[1].boundingBoxOfPath
        let beakLeft = SparrowGeometry.silhouette(for: left)[1].boundingBoxOfPath
        #expect(beakRight.minX > SparrowGeometry.bodyCentre.x)
        #expect(beakLeft.maxX < SparrowGeometry.bodyCentre.x)
    }

    @Test("settling down sinks the body over feet that stay on the ground")
    func quietKeepsTheFeetDown() {
        let quiet = SparrowAnimation.restPose(for: .quiet, showsBadge: false)
        let idle = SparrowAnimation.restPose(for: .idle, showsBadge: false)
        #expect(SparrowGeometry.silhouette(for: quiet)[3].boundingBoxOfPath == SparrowGeometry.silhouette(for: idle)[3].boundingBoxOfPath)
        #expect(SparrowGeometry.silhouette(for: quiet)[0].boundingBoxOfPath.minY > SparrowGeometry.silhouette(for: idle)[0].boundingBoxOfPath.minY)
    }
}
