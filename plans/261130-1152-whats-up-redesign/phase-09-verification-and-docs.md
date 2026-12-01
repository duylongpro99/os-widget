---
phase: 9
title: "Verification and docs"
status: done
priority: P1
effort: "3h"
dependencies: [1, 2, 3, 4, 5, 6, 7, 8]
---

# Phase 9: Verification and docs

## Goal
Prove the redesign works end to end and bring the docs in line with the new behaviour.

## Files to Create / Modify
- Modify: `apps/macos/README.md`, `docs/architecture.md`, `docs/prd.md`, `docs/setup-guide.md`
- Modify: `scripts/acceptance-menu-bar.sh`, `scripts/acceptance-widget.sh` only if their checks read the old name or icon

## Tasks & Steps
1. `cd apps/macos/OSWidgetKit && swift test`; `xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates build`.
2. Run the acceptance scripts against the installed build.
3. Manual pass on the MacBook: every icon state, Reduce Motion, light and dark switch, list expansion and cap, window, widgets at all sizes and in dimmed mode, deep links, and a token-preserving reinstall.
4. Docs: the new name, the theme module and palette schedule, deep links, the list and window behaviour, and the PRD requirements that changed (FR-5 icon, FR-9 list, FR-10a click becomes the expand-to-read rule from the Validation Log, FR-13 widget sizes, new vocab widget).

## Verification
- All tests and both builds pass; the acceptance scripts pass; the manual checklist is recorded in a report under `plans/261130-1152-whats-up-redesign/reports/`.

## Outcome

Verified on the MacBook (reports: `acceptance-261130-self-check.md`, `review-261201-large-widget-fix.md`): `swift test` 351 tests pass, release build installed with token and data kept, the acceptance scripts pass except as listed below, and the large-widget blank bug found by the self-check is fixed and re-checked. Docs updated in the PRD, architecture, setup guide and macOS README.

Not verified on the machine:
- `acceptance-menu-bar.sh` criterion 4 (offline with Wi-Fi off, needs a second machine).
- The physical idle, offline and attention icon states (render only).
- The small items widget and both vocab widgets on the desktop, and the accented-mode controls (render only).
- Login Items still reads `OSWidget`, the `.app` file name; the rename is a plan non-goal.
