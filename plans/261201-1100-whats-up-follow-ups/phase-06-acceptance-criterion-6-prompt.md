---
phase: 6
title: "Acceptance criterion 6 prompt"
status: pending
priority: P3
effort: "0.5h"
dependencies: []
---

# Phase 6: Acceptance criterion 6 prompt

## Context

`scripts/acceptance-menu-bar.sh` `check_6` dates from before vocab had its own view: it is titled "Unknown
kind shows title and summary" and asks whether the card shows the title "vocab <run id>". The vocab card now
shows the word ("serendipity") and the summary, not the title, so the self-check marked it FAIL as a stale
criterion, not an app defect.

## Requirements

- Criterion 6 checks what the app shows for a vocab item: the word "serendipity" and the summary line, no
  error.
- Its heading, the PASS and FAIL messages and the usage text (if it lists the criterion) say "vocab card"
  instead of "unknown kind".
- The published envelope, wait logic and cleanup stay as they are.

## Files

Owns: `scripts/acceptance-menu-bar.sh` (`check_6` and any usage text for criterion 6). Phase 1 later edits
only the "start /Applications/OSWidget.app" warning line of the same file.

## Steps

1. Read the vocab card views (`Cards/VocabCardView.swift`, `Cards/Compact/CompactVocabView.swift`) to confirm
   which fields show in the popup and the list, and phrase the question from them (word and summary; IPA if
   it shows).
2. Change the heading, question, PASS and FAIL messages.
3. `bash -n scripts/acceptance-menu-bar.sh`; `grep -n "Unknown kind\|title and summary" scripts/acceptance-menu-bar.sh`
   finds nothing in `check_6`.

## Validation

- `bash -n` passes; the grep is empty for `check_6`.
- On-device PASS is phase 7.
- Report: `plans/261201-1100-whats-up-follow-ups/reports/cook-<date>-acceptance-criterion-6-prompt.md`.

## Risks

- None beyond the shared file with phase 1; the dependency orders them.

## Rollback

Revert the commit.
