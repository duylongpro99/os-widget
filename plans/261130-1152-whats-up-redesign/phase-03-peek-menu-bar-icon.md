---
phase: 3
title: "Peek menu bar icon"
status: done
priority: P1
effort: "6h"
dependencies: [1]
---

# Phase 3: Peek menu bar icon

## Goal
Replace the tray symbols with the Peek template icon and give each state its own short animation, as in direction C of the first demo.

## Files to Create / Modify
- Create: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/MenuBar/MenuBarIconState.swift`
- Create: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/MenuBar/PeekPose.swift` (pose model and keyframes per state)
- Create: `apps/macos/App/MenuBar/PeekIconRenderer.swift` (draws a pose into an 18 pt template `NSImage`)
- Create: `apps/macos/App/MenuBar/MenuBarIconAnimator.swift`
- Modify: `apps/macos/App/MenuBar/MenuBarController.swift` (`updateIcon` and `observeStore`)
- Create: `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/MenuBarIconStateTests.swift`

## Tasks & Steps
1. `MenuBarIconState.resolve(unreadCount:status:quietMode:isAnnouncing:)` returns one of idle, new, unread, quiet, offline, attention. Order: attention (`authFailed`, `notConfigured`) > offline (`offline`, `serverUnreachable`) > new > quiet > unread > idle. A separate `showsBadge` is true whenever there are unread items, so quiet and offline still show the dot.
2. `PeekPose`: head offset, eye style (open, happy, closed, wide, crossed), looking offset, wave angle, bang, "z", dashed outline, badge. Keyframes per state: new (rise and wave, played 3 times then rests in the unread pose), unread (happy eyes, badge pops once), quiet (sinks, "z" floats once), offline (looks left and right once, dashed arc), attention (shakes once with "!"), idle (one blink).
3. `PeekIconRenderer` draws a pose with Core Graphics into an `NSImage` marked `isTemplate`, so it follows the menu bar's light and dark tint. Cache frames per state.
4. `MenuBarIconAnimator` plays a state's frames at 30 fps for at most 2 s on a state change, then shows the rest pose. Under Reduce Motion (`NSWorkspace.shared.accessibilityDisplayShouldReduceMotion`) it shows the rest pose only. While idle, Peek blinks once at a random interval between 2 and 3 minutes (one 0.3 s frame run); no other loop runs while the state is unchanged. <!-- Updated: Validation Session 1 - idle blink every 2-3 minutes -->
5. "New" starts when the store's announcement serial changes, the same trigger the popup uses.
6. Accessibility description: "What's up" plus the status message and "có mục chưa đọc", as today.

## Verification
- `swift test --filter MenuBarIconStateTests` covers every status, quiet on and off, unread zero and non-zero, and the announcing flag.
- Manual: publish an item (new plays 3 times, then unread), turn quiet mode on, unplug the network, set a wrong token; each state animates once and rests. Turn on Reduce Motion: no animation.
- Activity Monitor: the app's CPU returns to idle within 2 s after a state change.

## Outcome
Done on 2026-11-30. Unit tests and the app build pass, and the six rest poses and sample animation frames were rendered at 18 pt @1x and @2x off screen and checked against the design. The on-screen checks (each state animating once and resting, light and dark menu bars), the Reduce Motion check and the Activity Monitor CPU check against the installed build move to the final MacBook pass.
