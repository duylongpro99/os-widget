---
phase: 6
title: "Detail window"
status: done
priority: P2
effort: "4h"
dependencies: [1, 5]
---

# Phase 6: Detail window

## Goal
Add a larger window that shows one item at a time with a sidebar of all items, opened from the list by ⤢, a double-click or "Xem tiếp trong cửa sổ lớn".

## Files to Create / Modify
- Create: `apps/macos/App/Detail/DetailWindowController.swift`
- Create: `apps/macos/App/Detail/DetailWindowView.swift`
- Modify: `apps/macos/App/MenuBar/MenuBarController.swift` (owns the controller and passes the open callback to the list)

## Tasks & Steps
1. `DetailWindowController`: one reusable titled, resizable `NSWindow` titled "What's up", about 900 × 620 pt, frame saved with `setFrameAutosaveName`. Opening it closes the popover and activates the app.
2. `DetailWindowView`: `NavigationSplitView` with the visible items in the sidebar (unread bold) and the detail pane using `ItemDetailContent` with larger type and the Aurora band, plus the same footer actions as the list.
3. Toolbar previous and next buttons; ↑ and ↓ move between items; Esc closes the window.
4. Showing an item in the window marks it read. <!-- Updated: Validation Session 1 - read rule -->
5. When the shown item is deleted or expires, select its neighbour; when no items remain, show the empty state.
6. The window follows the current palette and the macOS appearance through `ThemeClock`.

## Verification
- Manual: open from each of the three entry points; previous and next and the arrow keys work; Esc closes; the frame is remembered after a restart; delete the shown item and the neighbour appears.

## Result
Done and merged into main. The on-screen checks above (the three entry points, arrows, Esc, the remembered frame, deleting the shown item) moved to the final MacBook pass; Esc closing the window could not be exercised offscreen.
