# Popup countdown bar: cook report

Outcome: the bar no longer redraws every frame. It is one linear Core Animation on a layer; the app's
CPU while the bar runs fell from about 5 % to about 0.6 % in the same Debug build comparison.
Not complete: the on-screen visual check did not succeed, and WindowServer rose (see below).

## Baseline (installed Release build, popup kept up 30 s, seconds 5-30 after `popup.shown`)

| Run | OSWidget % | WindowServer % |
|-----|-----------|----------------|
| 1 | 12.24 | 33.65 |
| 2 | 12.77 | 31.99 |
| 3 | 12.45 | 33.14 |
| Mean | 12.49 | 32.93 |

Procedure: `top -l 42 -s 1` on each process, sampled by index; `scripts/acceptance-menu-bar.sh 1` with its
confirmation answered after 36 s, because the script deletes its item (closing the popup) right after "y".

## Implementation

- `CountdownBarMotion` (new, pure): `running(fromFraction:duration:)`, `held(fraction:)`, `hidden`.
  `CountdownBarMotionTests`: 6 tests; failed before (no type), pass after.
- `CountdownBar`: first tried an implicit SwiftUI `.linear` animation of the width. It did not help: Debug
  OSWidget CPU stayed 5-7 % (SwiftUI still drives each frame in the app). So the bar is now an
  `NSViewRepresentable` whose layer runs a `CABasicAnimation` on `transform.scale.x`; the render server
  plays it. A new animation starts only when the motion changes, so popup redraws do not restart it.
  The plan's `TimelineView(.periodic)` fallback was not used because it still does per-frame work.

## Measurements on temp Debug builds (same procedure, same machine)

| Build | OSWidget % | WindowServer % |
|-------|-----------|----------------|
| Old bar (main), 3 runs | 5.37, 6.95, 3.10 | 26.48, 31.51, 27.06 |
| SwiftUI implicit animation, 3 runs | 6.77, 5.21, 5.40 | 41.49, 38.04, 44.71 |
| Core Animation layer, 3 runs | 0.74, 0.52, 0.59 | 35.51, 35.55, 37.69 |

OSWidget falls to about 0.6 % (about 10x lower than old Debug mean 5.1). WindowServer is about 8 points
higher than the old bar's Debug mean (28.3 to 36.2): this exceeds the "at most 2 points above baseline"
limit in the phase's Validation. The WindowServer figure is noisy (about 20-45 % with no popup activity of
its own), so phase 7 must repeat the paired measurement on the final Release install.

## Visual check

Not confirmed. A `screencapture -v` recording of the main display did not show the popup, so smooth emptying,
hold while the pointer is inside and resume were not seen. The recording also held unrelated screen
content and was deleted. Phase 7 should check the three behaviours on the desktop.

## Checks

- `swift test`: 357 tests in 32 suites pass (351 before, plus 6).
- `xcodegen generate` and Debug `xcodebuild` succeed (derived data deleted).
- `pluginkit` lists a single widget entry (the installed one); temp builds left no duplicate.
- Installed `/Applications/OSWidget.app` relaunched: one app process.

## Open questions

1. Does the popup bar hold and resume correctly with the pointer? (phase 7)
2. Does the WindowServer rise persist on the Release install? If so, is the OSWidget saving worth it?
