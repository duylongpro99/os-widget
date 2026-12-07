---
phase: 1
title: "Sparrow model and geometry"
status: done
priority: P1
effort: "3h"
dependencies: []
---

# Phase 1: Sparrow model and geometry

## Goal
Replace Peek's pose model, keyframes and geometry in OSWidgetKit with Sẻ's. One path builder serves both the menu bar renderer and the colour shape, so the drawing exists once.

## Files to Create / Modify
- Rename and rewrite: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/MenuBar/PeekPose.swift` → `SparrowPose.swift` (`SparrowPose`, `SparrowAnimation`)
- Rename and rewrite: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Theme/PeekGeometry.swift` → `SparrowGeometry.swift` (constants and `CGPath` builders for a pose)
- Rename: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Widget/PeekMood.swift` → `SparrowMood.swift` (same logic, returns `SparrowShape.Pose`)
- Modify: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/MenuBar/MenuBarIconState.swift` (doc comments only: "Peek" becomes "Sẻ")
- Rename and rewrite: `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/PeekGeometryTests.swift` → `SparrowGeometryTests.swift`
- Rename: `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/PeekMoodTests.swift` → `SparrowMoodTests.swift`
- Modify: `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/MenuBarIconStateTests.swift` (animation tests for the new keyframes)
- Modify: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Theme/PeekShape.swift` gets only the rename needed for the package to compile (`SparrowShape.Pose`); phase 3 rewrites its drawing.

## Geometry (24 × 24 grid, y down, from the demo)
| Part | Shape |
|------|-------|
| Body | circle, centre (11, 13.5), radius 6.6, filled |
| Beak | triangle (17.2, 10.4), (21.1, 11.7), (17.5, 13.6), filled |
| Tail | triangle (5.2, 15.8), (1.8, 14.9), (3.3, 18.3), filled |
| Feet | lines (9.6, 20.1)–(9.6, 22) and (12.6, 20.1)–(12.6, 22), width 1.4 |
| Eye (cut out) | open: dot (14, 11.3) r 1.15 · happy: curve (12.9, 11.7) → (15.1, 11.7), control (14, 10.3) · closed: line (12.9, 11.5)–(15.1, 11.5) · wide: dot r 1.6 |
| Wing (cut out) | curve (6.8, 13.4) → (13.2, 15.7), control (9.1, 17), width 1.4 |
| Chirp marks | lines (19.6, 7)–(20.9, 5.4) and (21.3, 9.2)–(23.2, 8.7), width 1.4 |
| Unread dot | top left, centre (4.6, 4.8), radius 2.6, with a clear ring out to 3.9 |
| "z" | top right, from (17, 2.2), 3 × 3.4 |
| "!" | top right, line (20.8, 1.2)–(20.8, 5.4), dot (20.8, 8.2) r 1.05 |

The "!" moves to the top right, unlike the demo, so the unread dot can stay top left in every state.

## Pose model
`SparrowPose` fields: `bodyOffset` (vertical, negative rises), `eye` (open, happy, closed, wide), `mirror` (1 faces right, −1 faces left; values in between squash the bird while it turns), `tilt` (degrees, around the feet at (11, 22)), `chirp` (0–1), `bang` (0–1), `zMark` (0–1 or nil), `dim` (1 normal, 0.5 dimmed), `badgeScale` (0 hidden, 1 full, above 1 while it pops). The fields `headOffset`, `waveAngle`, `lookOffset`, `dashedArc`, `badgeLeading` and the `crossed` eye go away.

## Rest poses and animations
| State | Rest pose | Animation (≤ 2 s) |
|-------|-----------|-------------------|
| idle | eye open | blinks once (0.3 s) |
| new | unread pose | hops twice (body up 2.6 at 0.18 s and 0.63 s), chirp marks pop at 0.3 s and fade by 1.1 s, dot pops at the end (about 1.3 s) |
| unread | eye happy, dot | dot pops (as today) |
| quiet | body down 1, eye closed | settles down, the "z" floats once |
| offline | dim 0.5, eye closed | turns to look left and back (mirror 1 → −1 → 1), then dims |
| attention | eye wide, "!" | shakes ±10° around the feet with the "!" |

The dot keeps full strength while the bird is dimmed.

## Tasks & Steps
1. Write `SparrowGeometry` with the constants above and builders that return `CGPath`s for a pose: `filled(for:)` (body, beak and tail, moved by `bodyOffset`, `mirror` and `tilt`), `strokes(for:)` (feet), `cutouts(for:)` (eye and wing, as stroked or filled paths), and `marks(for:)` (chirp marks, "z", "!"). Keep the badge centre and clear radius helpers.
2. Write `SparrowPose` and `SparrowAnimation` by porting the keyframe sampler from `PeekPose.swift` unchanged (30 fps, last frame equals the rest pose, numbers blend linearly, eye style holds the earlier keyframe).
3. Rename `PeekMood` to `SparrowMood`. The logic stays the same.
4. Update tests. Keep the state-rule tests in `MenuBarIconStateTests` as they are. Replace the Peek-specific ones: "new hops twice, chirps and rests as unread", "offline turns both ways once and rests dimmed", "attention shakes both ways", "quiet floats the z once". Keep "every animation ends in its rest pose", "no animation runs longer than two seconds", "frames run at thirty per second" and "idle blink takes about three tenths of a second".
5. `SparrowGeometryTests`: the clear ring around the dot misses the body, beak, tail and feet in every rest pose and at the highest hop. The "!", the "z" and the chirp marks stay clear of the dot and of each other. Every path stays inside the grid, from 0 to 24, at the extremes of the animations, because the larger 22 pt image leaves no spare room around it.

## Verification
- `cd apps/macos/OSWidgetKit && swift test` passes.
- `grep -rn "Peek" apps/macos/OSWidgetKit` returns nothing.

## Risks
- Template images at half alpha may look too faint on a light menu bar. Phase 4 checks the renders; if it is too faint, raise the dim to 0.6.
