---
phase: 5
title: "Verification and docs"
status: done
priority: P2
effort: "2h"
dependencies: [2, 3, 4]
---

# Phase 5: Verification and docs

## Goal
Prove that Sẻ matches the demo everywhere without asking the user to check by hand, and update the docs that name Peek.

## Files to Create / Modify
- Create: `plans/reports/design-261207-<hhmm>-sparrow-renders.html` (an off-screen render sheet; the session fills in `<hhmm>`)
- Modify: `docs/prd.md` (FR-5), `docs/architecture.md` (status item row, the icon paragraph, the widget paragraph), `apps/macos/README.md`
- Modify: the user's memory note `whats-up-redesign-decisions.md` (the menu bar icon is now Sẻ; Peek is replaced)

## Tasks & Steps
1. Render off screen, using the approach of the earlier Peek phase: the six rest poses and about four frames from each animation at the final menu bar size (22 pt) and at the old 18 pt for comparison, @1x and @2x, on light and dark menu bar colours. Also render `SparrowShape` on all five palettes in light and dark, and the three widget sizes. Put them side by side with the demo in the render sheet, open it, and check it.
2. Run the full checks: `swift test`, the app build, and `grep -rn "Peek" apps/macos docs` (only old plans may still mention Peek).
3. Install the Debug build and take a `screencapture` of the menu bar in light and dark. Compare Sẻ's height with the system icons beside it: it must be visibly larger than Peek was, and must not touch the top or bottom edge. (switch appearance by command and restore it afterwards). Trigger the unread state with a test item, then mark it read.
4. Update the docs with the new name and the new animations. Keep the state rules as they are.

## Verification
- The render sheet and the screenshots exist under `plans/reports/` and match the demo.
- Every success criterion in `plan.md` is ticked.

## Left for the user
- One look at the installed menu bar icon on the MacBook, because whether it looks good is a call only a person can make. Batch it into one short question at the end.
