---
phase: 5
title: "Popup countdown bar"
status: pending
priority: P2
effort: "2.5h"
dependencies: []
---

# Phase 5: Popup countdown bar

## Context

`CountdownBar` in `App/Popup/PopupContentView.swift` wraps the bar in `TimelineView(.animation(paused:))`,
so SwiftUI re-evaluates and redraws it every frame for the 30 s the popup stays up
([p04 review](../261130-1152-whats-up-redesign/reports/review-261130-arrival-greeting-popup.md) line 28).
Measured so far: 4–12 % CPU while the bar runs, 1–2 % after the popup closes (self-check); 51/31/16/13 % in
the first seconds then 0–6 % (MacBook pass; the bar's share was not isolated). `PopupCountdown`
(`OSWidgetKit/Popup/PopupPolicy.swift`) gives `remaining(at:)`, `duration`, `isPaused`; the controller pauses
it while the pointer is inside and resumes it after.

## Requirements

- The bar still empties smoothly with no visible steps, holds still while paused, continues from where it
  stopped on resume, and disappears when the popup closes.
- The app does no per-frame work while the bar runs.
- CPU is measured before and after on the installed app, with the same procedure.

## Files

Owns:
- Create `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Popup/CountdownBarMotion.swift`: a pure description of
  what the bar does at a moment: `running(fromFraction:duration:)`, `held(fraction:)` or `hidden`.
- `apps/macos/App/Popup/PopupContentView.swift`: `CountdownBar` only.
- Create `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/CountdownBarMotionTests.swift`.

## Steps

1. **Baseline first, on the build installed now** (main `8dbc627`, `/Applications/OSWidget.app`), before
   phase 1 reinstalls. Close the list, quiet mode off. Three runs: start
   `top -l 35 -s 1 -pid "$(pgrep -x OSWidget)" -stats pid,cpu` (and a second `top` for `WindowServer`) in
   the background, then trigger one popup with `scripts/acceptance-menu-bar.sh 1`. Leave the pointer away
   from the popup. Record per run the mean CPU over seconds 5–30 after `popup.shown`, and the mean of the
   three runs, for both processes. Delete the test items the script published if it does not.
2. **Test first.** `CountdownBarMotionTests`: a fresh countdown → `running(fromFraction: 1, duration: 30)`;
   paused with 10 s left → `held(fraction: 1/3)`; resumed with 10 s left → `running(fromFraction: 1/3,
   duration: 10)`; expired → `held(fraction: 0)`; no countdown → `hidden`. Fails today (no type).
3. **Implement.** Replace `TimelineView(.animation)` with a bar whose width is set once per countdown change:
   on `running`, set the start width without animation, then animate to zero with
   `.linear(duration:)` so Core Animation interpolates in the render server; on `held`, set the width with
   animations disabled (this also stops a running animation). Drive it from `onChange` of the model's
   countdown. If an implicit animation proves unreliable (it must not restart on unrelated redraws of the
   popup), fall back to `TimelineView(.periodic(from:by: 1.0 / 15))`, and say so in the report.
4. **Visual check.** Run the Debug build from a temp derived-data dir only after quitting the installed app,
   or wait for phase 7; record a 10 s screen capture of a popup (`screencapture -v`) and step through it:
   the width changes on consecutive frames, holds while the pointer is inside, resumes after. Remove the
   temp build and any duplicate `pluginkit` entry it registered (setup guide "Gỡ widget trùng").
5. **After measurement** happens in phase 7 on the final install with the step 1 procedure.

## Validation

- `swift test` passes, including `CountdownBarMotionTests`.
- `xcodebuild` compile-only Debug build succeeds.
- Report records the baseline (per run and mean, OSWidget and WindowServer) and the visual check:
  `plans/261201-1100-whats-up-follow-ups/reports/cook-<date>-popup-countdown-bar.md`.
- Phase 7: OSWidget mean CPU over seconds 5–30 at most half the baseline mean; WindowServer mean not more
  than 2 points above its baseline.

## Risks

- Moving the work to the render server could shift cost to `WindowServer`; that is why it is measured too.
- An implicit animation restarted by a parent redraw would make the bar jump; the visual check covers it.
- The first seconds of a popup cost more for other reasons (greeting, layout); seconds 5–30 exclude them.

## Rollback

Revert the branch; the controller and `PopupCountdown` are unchanged.
