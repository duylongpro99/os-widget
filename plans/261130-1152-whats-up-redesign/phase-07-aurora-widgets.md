---
phase: 7
title: "Aurora widgets"
status: done
priority: P1
effort: "6h"
dependencies: [1]
---

# Phase 7: Aurora widgets

## Goal
Restyle the items widget in Aurora at three sizes and add a "Từ của giờ này" vocab widget, both changing colour at slot boundaries.

## Files to Create / Modify
- Modify: `apps/macos/Widget/ItemsWidget.swift`, `ItemsWidgetView.swift`, `ItemRow.swift`, `ItemsProvider.swift`
- Create: `apps/macos/Widget/VocabWidget.swift`, `apps/macos/Widget/VocabWidgetView.swift`
- Modify: `apps/macos/Widget/OSWidgetWidgetBundle.swift`
- Modify: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Widget/WidgetKind.swift` (add the vocab kind)
- Modify: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Widget/WidgetSnapshot.swift` (add optional `latestVocab`)
- Modify: `apps/macos/App/Widget/WidgetReloader.swift` (reload both kinds)
- Modify: `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/WidgetSnapshotTests.swift`

## Tasks & Steps
1. Items widget on `AuroraBackground`: small shows the unread count, the newest title and Peek rising from the bottom edge; medium shows the newest item large with "Đã đọc" and "Xem chi tiết"; large adds four frosted rows under it. Keep the read and delete intents.
2. Vocab widget (small and medium): the latest vocab item's word, IPA, part of speech and first meaning. `WidgetSnapshot.latestVocab` carries it even when it is not among the newest six; decoding an old snapshot without the field gives `nil`.
3. Timelines: each provider returns entries for the current palette and for the next slot start (`PaletteSchedule.nextChange`), plus the existing expiry entry; the palette comes from the entry date so the app does not need extra reloads.
4. Dimmed and accented rendering: no mesh, ink text, `widgetAccentable` on the count, the unread dots and Peek.
5. Empty and not-yet-synced states keep their messages with the new name.

## Verification
- `swift test --filter WidgetSnapshotTests` including the old-snapshot decode case.
- Xcode previews for every size and state; on the desktop, add each widget and check light, dark and dimmed modes; at a slot boundary the colours change without opening the app.
- `scripts/widget-reload-count.sh` shows no more than 5 extra reloads per day from palette changes.

## Outcome
Done on 2026-11-30. Unit tests, the old-snapshot decode case and the app and widget build pass. The desktop checks (each widget in light, dark, dimmed and accented; the colour change at a slot boundary without opening the app) and `scripts/widget-reload-count.sh` against the installed build move to the final MacBook pass.
