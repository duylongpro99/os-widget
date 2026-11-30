---
phase: 4
title: "Arrival greeting popup"
status: done
priority: P2
effort: "2h"
dependencies: [1]
---

# Phase 4: Arrival greeting popup

## Goal
Make the arrival popup greet like a friend: a "What's up!" header with Peek and a short line per kind, over an Aurora band in the current palette.

## Files to Create / Modify
- Create: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Popup/Greeting.swift`
- Modify: `apps/macos/App/Popup/PopupContentView.swift`, `apps/macos/App/Popup/PopupPanel.swift`
- Modify: `apps/macos/App/Popup/PopupController.swift` (expose countdown progress for the bar)
- Create: `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/GreetingTests.swift`

## Tasks & Steps
1. `Greeting.line(for:)`: notification "<source> có tin cho bạn", vocab "Từ mới giờ này nè", generic "<source> vừa gửi báo cáo", unknown kind "Có tin mới cho bạn".
2. `Greeting.opener(previous:)` picks at random from "What's up!", "Yo!", "Ê!", "Hey!", never repeating the previous one; tests inject the random source. <!-- Updated: Validation Session 1 - rotating opener -->
3. Popup header: `PeekShape` avatar, the opener and the greeting line on an `AuroraBackground` band; the card below keeps the existing `CardView`.
4. A thin countdown bar at the bottom shows the remaining 30 s and stops while the pointer is inside, driven by the existing `PopupCountdown`.
5. Keep FR-6, FR-7, FR-8 and FR-10a behaviour unchanged: no focus, no sound, one popup, "+N" row, closing does not mark read.

## Verification
- `swift test --filter GreetingTests` and the existing `PopupPolicyTests`.
- Manual: publish one item of each kind; the greeting matches; the bar stops while hovering; keyboard focus stays in the front app.

## Completion
Done 2026-11-30. The manual checks above move to the final MacBook pass. The close button sits in the greeting band, so the popup is 32 px narrower than before.
