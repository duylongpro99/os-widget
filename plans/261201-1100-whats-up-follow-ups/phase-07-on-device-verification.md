---
phase: 7
title: "On-device verification"
status: pending
priority: P1
effort: "2.5h"
dependencies: [1, 2, 3, 4, 5, 6]
---

# Phase 7: On-device verification

## Context

The last phase. A session installs main with every fix and checks on the MacBook what the redesign left as
render-only or open, without asking the operator to look. It changes no product code; defects it finds go to
the supervisor as findings.

## Requirements

Seen by the session itself, with evidence in the report:
- the small items widget and the vocab widget small and medium on the desktop;
- the idle blink on the menu bar within 3 minutes;
- Reduce Motion: no animation frames;
- phases 2 to 6: the offline arc fix (render only, as the supervisor decided), the widget controls in
  Monochrome style, the vocab Peek pose, the countdown bar CPU and look, criterion 6;
- Login Items shows "What's up";
- `scripts/acceptance-widget.sh large-draw` and `preflight` PASS.

## Files

Owns: this plan's `plan.md` and phase statuses, and
`plans/261201-1100-whats-up-follow-ups/reports/acceptance-<date>-on-device.md`. No product code, docs or
scripts.

## Steps

1. `swift test` on main; install with the setup-guide section 1 block exactly; the setup-guide verify block;
   `scripts/acceptance-widget.sh preflight`.
2. **Rename.** `/Applications` contents, one `pluginkit` line, `sfltool dumpbtm` (only `local.oswidget`
   lines in the report), Login Items names through AX, `sync.applied` without a configuration prompt.
3. **Widgets on the desktop.** Through "Edit Widgets…", add the small "What's up" widget and "Từ của giờ
   này" small and medium, as the large-widget debug session did. Screenshot each in light and dark. Check the
   vocab Peek: with the word read and other items unread it rests (phase 4). Set the widget style to
   Monochrome in System Settings → Desktop & Dock, screenshot the medium and large items widgets ("Đã đọc"
   distinct from "Xem chi tiết", ✓ clear), then restore the style. Remove exactly the widgets this phase
   added.
4. **`scripts/acceptance-widget.sh large-draw`** with the default SINCE.
5. **Idle blink.** Needs zero unread items (plan question 1): note the unread ids, mark them read, record the
   menu bar region (`screencapture -v` or stills at 5 per second) for up to 3 minutes and find the closed-eye
   frames; then mark the same ids unread and confirm the unread count matches the start.
6. **Reduce Motion.** Turn it on through System Settings (AX), change state (quiet mode on and off from the
   menu), confirm the recording jumps straight to the new pose; turn it off and confirm with `NSWorkspace`.
7. **Countdown bar.** The phase 5 procedure, three runs; compare with the phase 5 baseline; step through a
   10 s capture for smoothness, pause on hover and resume.
8. **Criterion 6.** `scripts/acceptance-menu-bar.sh 6`.
9. **Restore and clean up.** Widgets added here removed, widget style, Reduce Motion, quiet mode, read states,
   appearance as found; test items with `acceptance-*` sources deleted; one `OSWidget` and one
   `OSWidgetWidget` process; no session processes left (`caffeinate`, recorders).
10. Mark phases and this plan done only when every check passed; otherwise leave the plan in progress and
    report the failures to the supervisor.

## Validation

Each line of the plan's success criteria has PASS evidence in the report, or a FAIL with the reason. The
report lists what was restored.

## Risks

- Marking items read changes real data; step 5 restores it and the report records the ids count (not the
  content).
- The old desktop widgets may need re-adding after the rename (plan question 3).
- The menu bar icon is tiny in recordings; crop at @2x and compare frames numerically if eyeballing fails.

## Rollback

Nothing to roll back in code. If the install misbehaves, the phase 1 rollback applies.
