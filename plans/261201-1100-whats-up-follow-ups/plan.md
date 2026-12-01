---
title: "What's up follow-ups"
description: "Rename the installed app to What's up.app, fix the offline Peek arc, widget accented mode, the vocab Peek pose, the popup countdown cost and a stale acceptance prompt, then verify on the MacBook."
status: pending
priority: P2
effort: 14h
branch: main
tags: [fix, macos, frontend]
blockedBy: []
blocks: []
created: 2026-12-01
---

# What's up follow-ups

## Overview

The What's up redesign ([plan](../261130-1152-whats-up-redesign/plan.md)) is done on main at `8dbc627`. Its
verification ([phase 9 Outcome](../261130-1152-whats-up-redesign/phase-09-verification-and-docs.md#outcome),
[self-check](../261130-1152-whats-up-redesign/reports/acceptance-261130-self-check.md)) left a short list of
defects and unverified items. This plan fixes the defects and closes the on-device checks.

## Outcome

Login Items shows "What's up"; the installed app is `/Applications/What's up.app` with the same bundle ids,
token and data. The offline Peek arc and the unread dot both read at 18 pt. Widget controls stay distinct
in accented mode. The vocab widget's Peek follows the vocab item. The popup countdown bar costs at most half
the CPU it costs today. Every item the redesign left as "render only" has been seen on the desktop.

## Decisions

- **D5 (operator, "Đổi tên (Đề xuất)")**: the installed app file becomes `What's up.app` so Login Items reads
  "What's up". Bundle ids (`local.oswidget.app`, `local.oswidget.app.widget`), the Keychain token and the App
  Group data stay. Installing removes the old `/Applications/OSWidget.app`. Install steps, scripts and docs
  follow the new path.
- **D6 (operator, "Theo hệ thống")**: relative times keep following the system locale. No change.
- **Supervisor**: the previous newest item collapsing while the list is open is accepted behaviour. The
  offline and attention icon states stay render-verified (no Wi-Fi off, no token change). The pre-redesign
  backup in `/private/tmp` needs no action.

### Rename approach (phase 1)

`PRODUCT_NAME: "What's up"` on the `OSWidget` app target only, with `PRODUCT_MODULE_NAME: OSWidget` and
`EXECUTABLE_NAME: OSWidget`, so the bundle is `What's up.app` while the process, module, scheme, targets,
widget extension and bundle ids keep their names. The app re-registers its login item once when its bundle
path changes, so the Background Task Management record carries the new name and path.

## Non-goals

- No change to bundle ids, App Group, Keychain service, module, scheme, target or widget kind names.
- No change to relative-time locale (D6) or to the list's collapse behaviour.
- No Wi-Fi-off test and no token change; offline and attention icons stay render-verified.
- No server, envelope or sync changes.

## Phases

| # | Phase | Status | Depends on |
|---|-------|--------|------------|
| 1 | [App file rename](./phase-01-app-file-rename.md) | Done | 5 (baseline recorded), 6 |
| 2 | [Offline Peek arc with badge](./phase-02-offline-peek-arc-badge.md) | Done | none |
| 3 | [Widget accented mode](./phase-03-widget-accented-mode.md) | Done | none |
| 4 | [Vocab widget Peek pose](./phase-04-vocab-widget-peek-pose.md) | Done | 3 |
| 5 | [Popup countdown bar](./phase-05-popup-countdown-bar.md) | Done | none |
| 6 | [Acceptance criterion 6 prompt](./phase-06-acceptance-criterion-6-prompt.md) | Done | none |
| 7 | [On-device verification](./phase-07-on-device-verification.md) | Pending | 1, 2, 3, 4, 5, 6 |

### Waves (at most 3 in parallel)

- **Wave A**: phases 3, 5, 6. Phase 5 records the CPU baseline on the build installed now, before anything
  reinstalls.
- **Wave B**: phases 1, 2, 4. Phase 1 is the only phase before 7 that installs to `/Applications`.
- **Wave C**: phase 7.

Why the edges: phases 1 and 6 both edit `scripts/acceptance-menu-bar.sh`; phases 3 and 4 both edit
`Widget/ItemsWidgetView.swift`; phase 1's install replaces the build phase 5 must measure first.

### File ownership

| File | Phase |
|------|-------|
| `apps/macos/project.yml` | 1 |
| `apps/macos/App/LaunchAtLogin.swift` | 1 |
| `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Config/LoginItemMigration.swift` (new) | 1 |
| `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/LoginItemMigrationTests.swift` (new) | 1 |
| `docs/setup-guide.md`, `docs/architecture.md`, `apps/macos/README.md` | 1 |
| `scripts/acceptance-widget.sh` | 1 |
| `scripts/acceptance-menu-bar.sh` | 6, then 1 (path warning line only) |
| `apps/macos/App/MenuBar/PeekIconRenderer.swift` | 2 |
| `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Theme/PeekShape.swift` | 2 |
| `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Theme/PeekGeometry.swift` (new) | 2 |
| `apps/macos/OSWidgetKit/Sources/OSWidgetKit/MenuBar/PeekPose.swift` | 2 |
| `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/PeekGeometryTests.swift` (new) | 2 |
| `apps/macos/Widget/ItemsWidgetView.swift` | 3, then 4 |
| `apps/macos/Widget/ItemRowActions.swift` | 3 |
| `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Theme/AuroraInk.swift` (new) | 3 |
| `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/AuroraInkTests.swift` (new) | 3 |
| `apps/macos/Widget/VocabWidgetView.swift` | 4 |
| `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Widget/PeekMood.swift` (new) | 4 |
| `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/PeekMoodTests.swift` (new) | 4 |
| `apps/macos/App/Popup/PopupContentView.swift` | 5 |
| `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Popup/CountdownBarMotion.swift` (new) | 5 |
| `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/CountdownBarMotionTests.swift` (new) | 5 |
| `/Applications/*` (install) | 1, then 7 |
| `plans/261201-1100-whats-up-follow-ups/reports/` | each phase writes its own report |

Phase 7 changes no tracked file except this plan's status and its report.

## Success Criteria

Each line is checked by a command or a recorded measurement in the phase reports.

- [ ] `cd apps/macos/OSWidgetKit && swift test` passes with 0 failures and more than 351 tests (the new
      tests from phases 1 to 5 included).
- [ ] The Release build product is `Build/Products/Release/What's up.app`; its `Info.plist` has
      `CFBundleIdentifier` `local.oswidget.app` and `CFBundleExecutable` `OSWidget`; it contains
      `Contents/PlugIns/OSWidgetWidget.appex` with bundle id `local.oswidget.app.widget`.
- [ ] On the MacBook: `test -d "/Applications/What's up.app" && test ! -e /Applications/OSWidget.app`.
- [ ] `pluginkit -m -v -i local.oswidget.app.widget` prints exactly one line, under
      `/Applications/What's up.app/`.
- [ ] `sfltool dumpbtm` lists exactly one item for `local.oswidget.app`, with the new path; System
      Settings → Login Items (read through AX) shows "What's up" and no "OSWidget". The record's `Name`
      field may stay "OSWidget": Background Task Management keeps the stored name and only
      `sfltool resetbtm`, which resets every app's items, would change it.
- [ ] After the rename install the app syncs without asking for configuration: a `sync.applied` log line
      within 60 s of launch and no `sync.status state=not_configured`.
- [ ] `scripts/acceptance-widget.sh preflight` and `scripts/acceptance-widget.sh large-draw` exit 0 on the
      final install; `bash -n` passes for both acceptance scripts.
- [ ] `PeekGeometryTests`: in the offline rest pose with the badge, every point of the dashed arc stays at
      least 0.9 pt (half the stroke) outside the badge's clear ring.
- [ ] `AuroraInkTests`: in accented and vibrant modes the "Đã đọc" fill differs from the "Xem chi tiết"
      fill, and the row check mark is not drawn in the secondary style.
- [ ] `PeekMoodTests`: the vocab pose is `unread` when the latest vocab item is unread and `idle` when it is
      read, whatever the other items' unread count.
- [ ] `CountdownBarMotionTests` pass, and the `OSWidget` process's mean CPU over seconds 5–30 of a popup is
      at most half of the baseline phase 5 records.
- [ ] `scripts/acceptance-menu-bar.sh 6` asks about the word "serendipity" and the summary, not the title,
      and passes on the final install.
- [ ] The phase 7 report records PASS for each on-device check, and the session's temporary changes (added
      widgets, Reduce Motion, widget style, read states) are back as they were.

## Unresolved questions

1. **Idle blink needs zero unread items.** Peek's idle state shows only when nothing is unread, and the
   self-check avoided marking real items read. Recommendation: let phase 7 note the unread item ids, mark
   them all read, watch the blink for up to 3 minutes, then mark the same ids unread again and confirm the
   count is back.
2. **Stale login item.** If `sfltool dumpbtm` still lists an `OSWidget` item for the deleted app after the
   app re-registers, may a session remove it in System Settings → Login Items through AX? Recommendation:
   yes; it points at a file that no longer exists, and the phase 1 report records the before and after.
3. **Desktop widgets from the old path.** If the widgets already on the desktop stop drawing after the
   rename, may the session remove and re-add the same widgets at the same sizes? Recommendation: yes; they
   belong to the same extension bundle id, so nothing is lost.
