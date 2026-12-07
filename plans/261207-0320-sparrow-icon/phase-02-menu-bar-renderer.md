---
phase: 2
title: "Menu bar renderer"
status: done
priority: P1
effort: "2h"
dependencies: [1]
---

# Phase 2: Menu bar renderer

## Goal
Draw `SparrowPose` as a 22 pt template image, larger than Peek's 18 pt, with filled shapes and the eye and the wing cut out, so the menu bar tints Sẻ for light and dark.
<!-- Updated: Validation Session 1 - the user wants the menu bar icon larger than today -->

## Files to Create / Modify
- Rename and rewrite: `apps/macos/App/MenuBar/PeekIconRenderer.swift` → `SparrowIconRenderer.swift`
- Modify: `apps/macos/App/MenuBar/MenuBarIconAnimator.swift` (types `SparrowIconRenderer`, `SparrowAnimation`, `SparrowPose`; comments)
- Modify: `apps/macos/App/MenuBar/MenuBarController.swift` (`imageScaling` and the doc comment)
- Regenerate: `apps/macos/OSWidget.xcodeproj` with `xcodegen` after the renames in phases 1–3. `project.yml` lists folders (`sources: [App]`, `[Widget]`, package `OSWidgetKit`), so the renamed files are picked up without editing it.

## Tasks & Steps
0. Size: set the image to 22 × 22 pt, capped by `NSStatusBar.system.thickness` so it never overflows a thinner menu bar. The bird is about 22 % larger than Peek. Set `button.imageScaling = .scaleNone` in `MenuBarController` so AppKit does not shrink it back. Keep `variableLength`. If the phase 5 screenshot shows Sẻ touching the menu bar edges, step down to 21 pt, and record the final size in this file.
1. In the drawing handler, scale to the 24 grid and draw in black at alpha `pose.dim`: fill `SparrowGeometry.filled(for:)`, stroke the feet, then draw `cutouts(for:)` with `.clear` blend mode so the menu bar shows through.
2. Draw the marks (chirp marks, "z", "!") at full alpha, with the same fade and drift rules for the "z" as today.
3. Draw the badge last: clear the ring, then fill the dot, as today.
4. Keep the per-pose image cache and the accessibility description copy logic as they are.
5. The animator logic does not change. Only the type names change.

## Verification
- `xcodebuild -project apps/macos/OSWidget.xcodeproj -scheme OSWidget -configuration Debug build` succeeds.
- Phase 4 renders the images off screen and reviews them.

## Risks
- `.clear` only cuts what has already been drawn in the same image. Drawing order (fill, then cut, then marks, then badge) must stay as listed.

## Final size

22 pt. On the 30 pt menu bar of this Mac the status item spans y 2–26 and Sẻ draws from y 5 to 23, clear of both edges (screenshot in `plans/reports/design-261207-1110-sparrow-renders.html`).
