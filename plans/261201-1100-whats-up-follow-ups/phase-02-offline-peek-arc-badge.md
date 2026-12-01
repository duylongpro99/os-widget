---
phase: 2
title: "Offline Peek arc with badge"
status: pending
priority: P3
effort: "1.5h"
dependencies: []
---

# Phase 2: Offline Peek arc with badge

## Context

In the offline rest pose with unread items, the badge's clear ring erases the right end of the dashed arc
(`render/offline-badge-ring-cut-diff-8x.png` in the self-check;
[p03 review](../261130-1152-whats-up-redesign/reports/review-261130-peek-menu-bar-icon.md) line 32).
Geometry today, on the 24 × 24 grid: the arc has radius 8 through (6.5, 4.5) and (17.5, 4.5);
`PeekIconRenderer.drawBadge` clears a circle of radius 4 (dot 3 + ring 1) around (20, 6), or (4, 6) when
`badgeLeading`. The arc's end (17.5, 4.5) is 2.9 from (20, 6), inside the ring; the leading position cuts
the left end the same way. The arc geometry is written twice: `PeekIconRenderer.drawDashedArc` and the
`.offline` case in `PeekShape`.

## Requirements

- At 18 pt, offline with the badge shows the whole dashed arc and the whole dot with its ring.
- Other states' badge positions do not move (the quiet "z" and attention "!" fixes from p03 stay).
- One source for the arc and badge geometry.

## Files

Owns:
- Create `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Theme/PeekGeometry.swift`: the arc (centre, radius,
  start and end angles), the badge centre for a pose, and the clear radius for a badge scale.
- `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Theme/PeekShape.swift`: read the arc from `PeekGeometry`.
- `apps/macos/OSWidgetKit/Sources/OSWidgetKit/MenuBar/PeekPose.swift`: only if the fix needs a new badge
  position flag for offline.
- `apps/macos/App/MenuBar/PeekIconRenderer.swift`: read arc and badge from `PeekGeometry`.
- Create `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/PeekGeometryTests.swift`.

## Steps

1. **Test first.** `PeekGeometryTests`: sample the arc every 0.25 pt; for `PeekAnimation.restPose(for:
   .offline, showsBadge: true)`, every sample is at least `clearRadius + 0.9` (half the 1.8 stroke) from the
   badge centre. Also assert unchanged badge centres for unread (20, 6), quiet and attention (4, 6). It
   fails today once `PeekGeometry` holds today's numbers (move the numbers first, run, see it fail).
2. **Fix.** Move the badge for offline only, to a spot clear of the arc, the head and the hands (for example
   low on the right beside the head, around (20.5, 13)); or another position that passes the test and reads
   well. Do not shrink the dot or drop the ring. Keep the arc unchanged so `PeekShape` in the widgets keeps
   its look.
3. **Render check.** An offscreen harness outside the repo renders the offline pose with and without the
   badge at 18 pt @1x and @2x and the other five states with the badge; look at the images, and compare the
   arc's pixels with and without the badge (they must match). Delete the harness; describe the result in
   the report.

## Validation

- `swift test` passes, including `PeekGeometryTests`.
- The render comparison shows identical arc pixels with and without the badge.
- `xcodebuild` compile-only Debug build succeeds.
- Report: `plans/261201-1100-whats-up-follow-ups/reports/cook-<date>-offline-peek-arc-badge.md`.

## Risks

- A new badge spot can collide with the eyes or the offline look-left/right animation; the harness renders
  the offline keyframes with the badge too.

## Rollback

Revert the branch; only drawing code and a test change.
