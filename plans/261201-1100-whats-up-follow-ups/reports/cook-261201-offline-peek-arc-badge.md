# Cook report: offline Peek arc with the unread badge

Outcome: at 18 pt the offline pose with the unread badge now shows the whole dashed arc and the whole dot with its ring.

## Cause
The badge's clear ring (radius 4 around (20, 6)) covered the right end of the arc, whose end point (17.5, 4.5) lies 2.9 from the badge centre.

## Changes
- `Theme/PeekGeometry.swift` (new): single source for the arc (radius, end points, centre, angles), the line width, the badge radius and ring, `badgeCentre(for:)` and `clearRadius(badgeScale:)`. The offline pose (dashed arc) puts the badge at (20.5, 10.5), low on the right beside the head; every other state keeps (20, 6) or (4, 6).
- `Theme/PeekShape.swift`: the offline arc reads from `PeekGeometry`; the arc itself is unchanged.
- `App/MenuBar/PeekIconRenderer.swift`: arc, line width, badge position and clear radius read from `PeekGeometry`.
- `PeekPose.swift` needed no change: the pose's `dashedArc` flag already identifies offline.
- `Tests/.../PeekGeometryTests.swift` (new): 4 tests.

## Test, fail before and pass after
With today's numbers moved into `PeekGeometry`, "offline with the badge keeps every arc point out of the badge's clear ring" failed (arc points sampled every 0.25 pt inside the 4.9 pt limit). After moving the badge it passes. Also asserted: the badge clears the head outline and right hand, stays inside the 24 grid, and the other states' badge centres are unchanged.

## Validation
- `swift test`: 355 tests in 32 suites pass (351 before, plus 4).
- Offscreen render (harness outside the repo, deleted): offline pose with and without the badge at 18 pt @1x and @2x. Pixels differing outside the badge ring: 0 at both scales (111 and 372 inked pixels without the badge), so the arc is identical. Viewed at 8x: the whole arc and dot show, nothing touches the head or hands. The other five states with the badge and five offline look-left/right keyframes with the badge also looked right (no collision with the eyes).
- `xcodegen generate` and Debug `xcodebuild` build: BUILD SUCCEEDED; derived data deleted. No duplicate widget registration (pluginkit lists only /Applications/OSWidget.app).
