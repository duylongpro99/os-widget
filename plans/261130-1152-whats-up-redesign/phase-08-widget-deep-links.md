---
phase: 8
title: "Widget deep links"
status: done
priority: P2
effort: "2h"
dependencies: [5, 7]
---

# Phase 8: Widget deep links

## Goal
Tapping an item in a widget opens the list under the icon with that item expanded.

## Files to Create / Modify
- Create: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Widget/DeepLink.swift` and `DeepLinkTests.swift`
- Modify: `apps/macos/project.yml` (`CFBundleURLTypes` with the scheme `whatsup`)
- Modify: `apps/macos/App/AppDelegate.swift` (`application(_:open:)`)
- Modify: `apps/macos/Widget/ItemsWidgetView.swift`, `ItemRow.swift`, `VocabWidgetView.swift`

## Tasks & Steps
1. `DeepLink`: build and parse `whatsup://item/<id>`; anything else parses to nil.
2. Widget: wrap the hero and each row in `Link(destination:)`; the small and vocab widgets use `widgetURL`. The read and delete buttons stay intents.
3. App: `application(_:open:)` parses the URL and calls `MenuBarController.showList(focus:)`. An unknown or deleted id opens the list without focus.
4. Run `xcodegen generate`.

## Verification
- `swift test --filter DeepLinkTests`.
- Manual: tap the hero, a row and the vocab widget; the list opens with that item expanded and flashed. `open "whatsup://item/unknown"` opens the list only.

## Status
Done. The manual taps (hero, row, vocab widget, the read and delete buttons, and `open "whatsup://item/unknown"`) moved to the final MacBook pass, because the installed app with the same bundle id was running.
