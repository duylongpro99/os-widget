---
title: "What's up redesign"
description: "Rebrand the macOS app to What's up with the Peek menu bar icon, five soft gradient palettes that change by time slot, Aurora widgets, an expanded item list and a detail window."
status: done
priority: P1
effort: 34h
branch: main
tags: [feature, frontend, macos]
blockedBy: []
blocks: []
created: 2026-11-30
---

# What's up redesign

## Overview

Rebrand the macOS app to What's up with the Peek menu bar icon, five soft gradient palettes that change by time slot, Aurora widgets, an expanded item list and a detail window. The design was approved through HTML demos; this plan turns it into Swift.

Design sources (open in a browser):
- `plans/reports/design-261130-1830-whats-up-aurora-detail-demo.html`: palettes, schedule, Aurora widgets, list, detail window (the approved reference).
- `plans/reports/design-261130-1756-whats-up-redesign-demo.html`: Peek icon direction C, its six states, the "What's up!" greeting.

## Decisions (from the user)

- Name "What's up" everywhere the user sees it. Bundle ids `local.oswidget.*`, Keychain, App Group and the `OSWidgetKit` module stay.
- Peek menu bar icon, template image, one short animation per state; animation runs on a state change only.
- Five palettes (Sương sớm, Trà xanh, Biển lặng, Hoàng hôn dịu, Oải hương), one per slot 05–09, 09–13, 13–17, 17–20, 20–05, order shuffled each day. Light and dark variants follow the macOS appearance.
- Widget content style Aurora. Detail lives in the list under the icon; the newest item is always expanded with its full content, capped in height with "Xem tiếp trong cửa sổ lớn" when too long. The ⤢ button and a double-click both open a larger window.

## Non-goals

- No server, envelope or sync changes. No new content kinds.
- No rename of the Xcode project, targets, product name or module.
- No sound on arrival; the popup still never takes focus (FR-7).

## Phases

| # | Phase | Status |
|---|-------|--------|
| 1 | [Theme palettes and schedule](./phase-01-theme-palettes.md) | Done |
| 2 | [Rebrand](./phase-02-rebrand.md) | Done |
| 3 | [Peek menu bar icon](./phase-03-peek-menu-bar-icon.md) | Done |
| 4 | [Arrival greeting popup](./phase-04-arrival-greeting-popup.md) | Done |
| 5 | [Item list with expanded newest item](./phase-05-item-list-expanded.md) | Done |
| 6 | [Detail window](./phase-06-detail-window.md) | Done |
| 7 | [Aurora widgets](./phase-07-aurora-widgets.md) | Done |
| 8 | [Widget deep links](./phase-08-widget-deep-links.md) | Done |
| 9 | [Verification and docs](./phase-09-verification-and-docs.md) | Done |

Dependencies: 1 before 3, 4, 5, 6, 7. 5 before 6. 5 and 7 before 8. 9 last. Phase 2 is independent.

## Success Criteria

- [x] Every user-visible "OS Widget" reads "What's up"; the saved token and widget data survive the update. (Login Items still shows the `.app` file name `OSWidget`; the product rename is a non-goal.)
- [ ] The menu bar icon is Peek and plays its state's animation once per change (plus an idle blink every 2 to 3 minutes), none under Reduce Motion. (Left open: the idle, offline and attention states were only rendered, not seen on the menu bar; see the self-check report.)
- [x] Widget, popup, list and window use the same palette at any moment; it changes at slot boundaries and follows light or dark mode.
- [x] The list shows the newest item fully expanded, capped when long; other items expand in place; ⤢ and double-click open the window.
- [x] Tapping a widget item opens the list with that item expanded.
- [x] `swift test` passes and the app and widget build with `xcodebuild`.

## Validation Log

### Session 1 (2026-11-30)
- Read state: expanding a collapsed row, opening its link or opening it in the window marks it read. The always-expanded newest item stays unread until the user marks it or opens its link. Replaces the FR-10a click rule. Propagated to phases 5, 6, 9.
- Greeting: rotate at random between "What's up!", "Yo!", "Ê!" and "Hey!", never the same twice in a row. Propagated to phase 4.
- Vocab widget sizes: small and medium. Phase 7 already matches.
- Idle Peek blinks once every 2 to 3 minutes; still nothing under Reduce Motion. Propagated to phase 3.
- Whole-plan sweep: phase links resolve, `ak plan validate` passes, dependencies are consistent.
