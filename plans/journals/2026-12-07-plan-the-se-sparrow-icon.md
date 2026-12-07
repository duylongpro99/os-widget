---
title: Plan the Sẻ sparrow icon
date: 2026-12-07
summary: Two icon design rounds led to replacing Peek with the Sẻ sparrow; a five-phase plan is ready.
---

# Plan the Sẻ sparrow icon

## What happened
The user asked for alternatives to the Peek menu bar mascot. Round one (plans/reports/design-261207-1000-whats-up-icon-alternatives-demo.html) offered seven thin-line concepts. The user rejected them as not pretty: at 18 px thin strokes read like generic system symbols. Round two (plans/reports/design-261207-1014-whats-up-icon-alternatives-round2-demo.html) switched to filled silhouettes with cut-out details and added a coloured app-icon preview per concept. The user picked "Sẻ", a round sparrow.

## Decision
Plan plans/261207-0320-sparrow-icon replaces Peek everywhere (menu bar, popup, list, detail window, widgets). One SparrowGeometry path builder feeds both the template renderer and the SwiftUI shape. Colour places use a solid silhouette. The menu bar image grows from 18 pt to 22 pt at the user's request. The app gets its first app icon, Sẻ on the Trà xanh gradient. MenuBarIconState, the blink schedule, the 2 s and 30 fps limits and Reduce Motion behaviour stay unchanged.

## Next steps
Implement on a new branch feat/sparrow-icon from main with /ak-cook. Phase 5 verifies with off-screen renders and menu bar screenshots before asking the user for one final look.

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.
