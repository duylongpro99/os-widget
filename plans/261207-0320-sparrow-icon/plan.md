---
title: "Replace Peek with the Sẻ sparrow"
description: "Replace Peek with Sẻ, a round filled sparrow, everywhere it appears, enlarge the menu bar icon to 22 pt and add a Sẻ app icon."
status: in-review
priority: P2
effort: 11h
branch: feat/sparrow-icon
tags: [feature, frontend, macos]
blockedBy: []
blocks: []
created: 2026-12-07
---

# Replace Peek with the Sẻ sparrow

## Overview

Replace the Peek character with Sẻ, a round filled sparrow with cut-out details, in the menu bar icon, the popup, the item list, the detail window and both widgets. Make the menu bar icon larger than today, and give the app its first app icon. On 2026-12-07 the user picked Sẻ from the second round of icon designs (`plans/reports/design-261207-1014-whats-up-icon-alternatives-round2-demo.html`, card "Sẻ"). That demo is the visual reference, and phase 1 lists its coordinates.

## Outcome, constraints, non-goals

- **Outcome:** every place that draws Peek today draws Sẻ instead, in all six states, matching the demo.
- **Contract that stays:** `MenuBarIconState` and its priority order, `IdleBlinkSchedule` (one blink every 120–180 s), animations at 30 fps and never longer than 2 s, nothing plays under Reduce Motion, the unread dot shows in every state while unread items exist, a template image in the menu bar, and `widgetAccentable` in widgets.
- **What changes:** the drawing, the pose model, the keyframes, the type names (`Peek*` becomes `Sparrow*`), the menu bar image size (18 pt → 22 pt), and a new app icon.
- **Non-goals:** a Dock icon (the app stays menu-bar only), new states, changes to the palettes or the Aurora layout, and the web app.

## Phases

| # | Phase | Status |
|---|-------|--------|
| 1 | [Sparrow model and geometry](./phase-01-sparrow-model.md) | Done |
| 2 | [Menu bar renderer](./phase-02-menu-bar-renderer.md) | Done |
| 3 | [Colour shape and call sites](./phase-03-colour-shape-and-call-sites.md) | Done |
| 4 | [App icon](./phase-04-app-icon.md) | Done |
| 5 | [Verification and docs](./phase-05-verification-and-docs.md) | Done; the user's look at the menu bar is pending |

Phase 1 comes first. Phases 2, 3 and 4 all depend on it and touch different files, so they can run in parallel; only the `xcodegen` regeneration must run once after all three. Phase 5 comes last. Work on a new branch `feat/sparrow-icon` from `main`, because the current branch holds language-pack work.

## Success Criteria

- [x] `swift test` passes in `apps/macos/OSWidgetKit`, and the sparrow tests replace the Peek tests that cover the same rules.
- [x] `xcodebuild ... -scheme OSWidget build` succeeds, and `grep -rn "Peek" apps/macos` finds nothing outside git history and old plans.
- [x] The menu bar icon is drawn at 22 pt (or 21 pt if 22 touches the edges), visibly larger than Peek in a side-by-side screenshot.
- [x] The built app has an `AppIcon.icns` that matches the demo's Sẻ app icon at 512 and 32 px.
- [x] Off-screen renders of the six rest poses at the new size (@1x and @2x, light and dark menu bars) and of sample animation frames match the demo. They are saved under `plans/reports/` and reviewed by the session itself.
- [x] The popup, list, detail window and the small, medium and large widgets show Sẻ. Each is checked from an off-screen render or a screenshot.
- [x] `docs/prd.md` (FR-5), `docs/architecture.md` and `apps/macos/README.md` describe Sẻ instead of Peek.

## Validation Log

### Session 1 (2026-12-07)
- Colour places (popup, list, window, widgets) use a solid silhouette with cut-outs, like the menu bar icon. Confirmed by the user; applied in phase 3.
- Add a Sẻ app icon in this plan. Requested by the user; added as phase 4.
- Offline fades the bird to half strength with the eye closed, and the dot stays at full strength. Confirmed by the user; phase 1 as written.
- The menu bar icon must be larger than today. Requested by the user during planning; phase 2 sets 22 pt, phase 5 checks it.

## Result (2026-12-07)

Implemented on `feat/sparrow-icon`. Evidence: `plans/reports/design-261207-1110-sparrow-renders.html` (renders next to the demo, the real menu bar, the installed icon) and the cook report `plans/reports/cook-261207-1120-sparrow-icon.md`.

Deviations from the phase text, each forced by the geometry or the build:
- The "!" does not tilt with the bird: tilted 10° around the feet it would leave the 24 grid. It pops in place at the top right.
- The dot's clear ring grows with the dot only up to full size, so the pop (1.3×) narrows the ring instead of cutting the body.
- The geometry test checks the ring against every frame where the dot shows. At the top of a hop the body is 2.2 from the dot against a 3.9 ring, so the dot stays hidden until Sẻ lands, as in the demo.
- The "z" drifts into its design position (17, 2.2) instead of past it, so it stays inside the grid.
- When Sẻ settles down (quiet), the body sinks over the feet and the feet stay on the ground, as in the demo; when it hops, the feet go up too.
- `SparrowAnimation` lives in its own file, so the icon script compiles only `SparrowPose.swift` and `SparrowGeometry.swift`.
- Paths come back already outlined (`[CGPath]` ready to fill): `silhouette(for:feet:)`, `cutouts(for:wingWidth:)`, `marks(for:)`, `badge(for:)`, `badgeClearing(for:)`.
- After review, the dot moved from (4.6, 4.8) to (4.2, 4.4) so its ring misses the head at the far left of the attention shake, and the shake and hop peaks moved onto frame times.
- Installed with the setup guide's Release route instead of a Debug build, since that guide is the one install route and the installed app was a Release build.
