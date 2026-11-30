---
phase: 1
title: "Theme palettes and schedule"
status: done
priority: P1
effort: "4h"
dependencies: []
---

# Phase 1: Theme palettes and schedule

## Goal
Give the app and the widget one shared source for the current palette and an Aurora background view, so every surface shows the same colours at the same moment.

## Files to Create / Modify
- Create: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Theme/Palette.swift`
- Create: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Theme/PaletteSchedule.swift`
- Create: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Theme/AuroraBackground.swift`
- Create: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Theme/PeekShape.swift` (SwiftUI drawing of Peek, shared by popup, list, window and widget)
- Create: `apps/macos/App/ThemeClock.swift` (app-side observable that publishes the current palette)
- Create: `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/PaletteScheduleTests.swift`

## Tasks & Steps
1. `Palette`: an enum of the five ids with display names and three light and three dark stops each, values copied from the approved demo (`.pal-*` rules). Text ink `#1f2430` light, `#eef0f4` dark.
2. `PaletteSchedule`: slot starts 5, 9, 13, 17, 20 in local time. `palette(at:calendar:)` shuffles the five ids with a seeded generator keyed on the local calendar day (no system randomness, so the app and the widget extension compute the same order). Hours 00–05 belong to the previous day's 20–05 slot so the colour does not change at midnight. `nextChange(after:calendar:)` returns the next slot start for widget timelines and the app timer.
3. `AuroraBackground`: a `MeshGradient` built from the palette, picking light or dark stops from `colorScheme`. When `widgetRenderingMode` is not full colour, draw a plain background so the dimmed and accented widget modes stay readable.
4. `PeekShape`: Peek face, eyes per pose, ground line and hands, as a SwiftUI view with a face style (white or palette gradient).
5. `ThemeClock` (app): holds the current palette, schedules a timer at `nextChange`, and also refreshes on wake (`NSWorkspace.didWakeNotification`) and on clock changes (`NSSystemClockDidChange`). Injected through the SwiftUI environment.

## Verification
- `cd apps/macos/OSWidgetKit && swift test --filter PaletteScheduleTests`
- Tests cover: each day uses all five palettes once; the same day gives the same order; slot boundaries (04:59 vs 05:00, 19:59 vs 20:00); 00:30 matches the previous day's 20:00 palette; `nextChange` across midnight and a DST change day.

## Risks
- `MeshGradient` cost in the widget: keep it at 3×3 points. Fall back to layered radial gradients if a widget preview shows it is slow.
