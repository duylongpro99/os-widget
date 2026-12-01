---
phase: 3
title: "Widget accented mode"
status: pending
priority: P2
effort: "2h"
dependencies: []
---

# Phase 3: Widget accented mode

## Context

In the accented and vibrant widget rendering modes (macOS widget style "Monochrome", and dimmed desktop
widgets), the "Đã đọc" pill looks the same as "Xem chi tiết", and the ✓ on large-widget rows is faint
(self-check, render only). Cause in code: `AuroraInk` in `Widget/ItemsWidgetView.swift` sets both
`softFill` and `strongFill` to `Color.primary.opacity(0.12)` outside `.fullColor`, and `ItemRowActions`
draws `checkmark.circle` in `.secondary` at `.imageScale(.small)`.

## Requirements

- In accented and vibrant modes, "Đã đọc" reads as the primary action and "Xem chi tiết" as the secondary
  one, at a glance.
- The ✓ on large rows is as visible as the row title; the 🗑 may stay quieter.
- Full-colour mode looks exactly as today.

## Files

Owns:
- Create `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Theme/AuroraInk.swift`: move `AuroraInk` here
  (public), next to `AuroraBackground`, which already imports WidgetKit. Add what the controls need to tell
  the modes apart (for example a strong-pill style that is filled and accentable versus a soft outlined or
  low-opacity one, and an action emphasis for the ✓).
- `apps/macos/Widget/ItemsWidgetView.swift`: remove the moved struct; `HeroButtons` and `pill` use the new
  values; mark the strong pill `.widgetAccentable()` so the system tints it.
- `apps/macos/Widget/ItemRowActions.swift`: the ✓ uses the emphasised style (for example
  `checkmark.circle.fill`, primary, accentable); the trash stays secondary.
- Create `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/AuroraInkTests.swift`.

## Steps

1. **Test first.** `AuroraInkTests` (after the move, before changing values):
   - for `.accented` and `.vibrant`, the strong pill's fill differs from the soft pill's fill, and the
     strong pill is marked accentable while the soft one is not;
   - for `.accented` and `.vibrant`, the check mark's emphasis is not the secondary style;
   - for `.fullColor`, light and dark, every value equals today's (ink, ink 0.12, ink, base, base 0.38).
   The first two fail with today's values.
2. **Implement** the new values and use them in the two views.
3. **Render check.** An offscreen harness outside the repo renders `ItemsWidgetContent` medium and large with
   the ink built for `.accented` (and `.vibrant`) and for `.fullColor`, light and dark. "Đã đọc" and
   "Xem chi tiết" must differ clearly in the accented images; the ✓ must be as dark as the title. Delete the
   harness; describe it in the report. The real Monochrome desktop check is phase 7.

## Validation

- `swift test` passes, including `AuroraInkTests`.
- `xcodebuild` compile-only Debug build succeeds.
- Render images described in the report: accented pills distinct, ✓ clear; full colour unchanged.
- Report: `plans/261201-1100-whats-up-follow-ups/reports/cook-<date>-widget-accented-mode.md`.

## Risks

- The system replaces colours in accented mode; only opacity, fill versus outline and accentable groups
  survive. Rely on those, not on hues.
- The large-widget row has a fixed 62 pt age frame with 0.83 pt to spare; a bigger ✓ must not take width
  from the title's layout. Keep the button's frame size, or re-check the row at 344 × 344.

## Rollback

Revert the branch.
