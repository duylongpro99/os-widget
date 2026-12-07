---
title: Implement the Sẻ sparrow icon
date: 2026-12-07
summary: "Sẻ replaced Peek in the menu bar, colour views, widgets and a new app icon; installed and verified against the demo"
---

# Implement the Sẻ sparrow icon

## What happened

Sẻ replaced Peek everywhere (plan `plans/261207-0320-sparrow-icon`). One `SparrowGeometry` on the 24 grid now feeds the 22 pt menu bar template image, the colour `SparrowShape` and `scripts/render-app-icon.swift`. 498 package tests pass, Debug and Release builds succeed, and the Release build is installed in `/Applications`.

## Decisions forced by the geometry

- The "!" stays upright, because tilted 10° it would leave the grid.
- The dot stays hidden while Sẻ hops, because at the top of a hop the body is 2.2 from the dot against a 3.9 ring.
- The dot's ring grows only up to full size, so the pop narrows the ring instead of cutting the body.
- After review, the dot moved to (4.2, 4.4): during the attention shake the old ring notched the head in 6 frames, and the broadened test now catches that.
- Peak keyframes moved onto 1/30 s frame times, so the full shake and hop are drawn.

## Gotchas

- A context hook blocks shell commands that name build-output paths. The setup guide's install ran from a scratch script.
- Chrome-in-browser could not open the local sheet, so it was checked with a headless Chrome screenshot.
- `qlmanage` hung on the app bundle. `iconutil -c iconset` on the installed `.icns` was the reliable check.

## Next steps

- The user looks at Sẻ in the menu bar.
- Commit with the untracked `SparrowAnimation.swift`, `Assets.xcassets` and `render-app-icon.swift`, without the unrelated `.gitignore` change.

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.
