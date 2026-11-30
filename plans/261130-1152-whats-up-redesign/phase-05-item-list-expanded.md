---
phase: 5
title: "Item list with expanded newest item"
status: done
priority: P1
effort: "6h"
dependencies: [1]
---

# Phase 5: Item list with expanded newest item

## Goal
Redesign the list under the icon so the newest item always shows its full content, other items are one line that expands in place, and any item can open in the larger window.

## Files to Create / Modify
- Modify: `apps/macos/App/MenuBar/ItemListView.swift` (header, list, `ItemListModel`)
- Create: `apps/macos/App/MenuBar/ExpandedItemCard.swift` (Aurora band, full content, footer actions)
- Create: `apps/macos/App/MenuBar/CollapsedItemRow.swift`
- Create: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Cards/ItemDetailContent.swift` (full content per kind, shared with the window)
- Modify: `apps/macos/App/MenuBar/MenuBarController.swift` (popover size, `showList(focus:)`, open-window callback)
- Create: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/MenuBar/ListExpansion.swift` and its tests

## Tasks & Steps
1. Header: Peek, "What's up", unread count; keep the sync status banner.
2. `ListExpansion` (pure, tested): the first visible item is always expanded; other ids toggle; ids that disappear are dropped; `focus(id)` expands an item. `ItemListModel` holds it and clears it when the list closes.
3. `ExpandedItemCard`: an Aurora band with source avatar, time, kind badge, read badge and title (vocab shows the word large, IPA and the pronounce button), then `ItemDetailContent`, then a footer: mark read or mark unread (`store.markRead` / `store.markUnread`), open link, ⤢, delete.
4. Height cap: the content area of the newest item is capped at 320 pt. When the measured content is taller, clip it with a fade and show "Xem tiếp trong cửa sổ lớn", which opens the window on that item.
5. `CollapsedItemRow`: unread dot, title, source, kind and age, chevron. A click expands it in place; several items can be open at once.
6. Double-clicking an expanded card (outside its buttons and links) or pressing ⤢ opens the detail window on that item (Phase 6 provides the window; until then the callback is a no-op that logs).
7. `focus(id)`: expand the item, scroll to it with `ScrollViewReader`, and flash its border; used by deep links in Phase 8. New items that arrive while the list is open keep the existing highlight.
8. The popover grows to about 410 pt wide and up to 600 pt tall.

## Verification
- `swift test --filter ListExpansionTests`.
- Manual: the newest item is expanded on every open; a long blog item shows the fade and the "Xem tiếp" button; expanding three rows works; mark read and unread update the badge, the icon and the widget.

## Read semantics
<!-- Updated: Validation Session 1 - read rule -->
- Expanding a collapsed row, opening its link or opening it in the window marks it read through `store.markRead`. The newest item, expanded by default, stays unread until the user marks it or opens its link. Collapsing never changes the read state. `ListExpansion` reports which ids were expanded by the user so the view knows when to mark read; cover this in its tests.

## Completion
Done. Reviewed and merged into main; the on-screen checks (newest item expanded on each open, long blog fade, three open rows, read and unread updating the badge, icon and widget, the focus flash, a link click not triggering the double-click) move to the final MacBook pass.
