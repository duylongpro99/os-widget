---
phase: 4
title: "Vocab widget Peek pose"
status: pending
priority: P3
effort: "1h"
dependencies: [3]
---

# Phase 4: Vocab widget Peek pose

## Context

`VocabWidgetContent` draws its header Peek with `PeekMood.pose(for: entry.snapshot)`, the same rule as the
items widget: `unread` when any item is unread, `idle` when all are read, `quiet` when the store is empty,
`offline` when there is no snapshot ([p07 review](../261130-1152-whats-up-redesign/reports/review-261130-aurora-widgets.md),
self-check "Tư thế Peek trên widget vocab"). So a read word still shows the happy unread Peek when other
items are unread. `PeekMood` lives in `Widget/ItemsWidgetView.swift`, outside the tested package.

## Requirements

Vocab widget Peek:
- no snapshot → `offline`;
- snapshot without a vocab item → `quiet`;
- latest vocab item unread → `unread`;
- latest vocab item read → `idle`.

The items widget keeps its current rule.

## Files

Owns:
- Create `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Widget/PeekMood.swift`: move `PeekMood` here (public)
  and add `vocabPose(for:)`.
- `apps/macos/Widget/ItemsWidgetView.swift`: remove the moved enum only (after phase 3 has merged).
- `apps/macos/Widget/VocabWidgetView.swift`: use `PeekMood.vocabPose(for:)`.
- Create `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/PeekMoodTests.swift`.

## Steps

1. **Test first.** `PeekMoodTests` with `WidgetSnapshot` fixtures: the four vocab cases above, including a
   read vocab item with three other unread items → `idle`, and an unread vocab item with every other item
   read → `unread`; plus the items rule's four existing cases unchanged. The vocab cases fail today (no
   `vocabPose`; with the shared rule the read-word case returns `unread`).
2. **Implement** the move and the new function; switch the vocab view.
3. **Render check.** An offscreen harness outside the repo renders the vocab widget small and medium with a
   read word plus other unread items (Peek resting, eyes open) and with an unread word (happy eyes). Delete
   it; describe it in the report.

## Validation

- `swift test` passes, including `PeekMoodTests`.
- `xcodebuild` compile-only Debug build succeeds.
- Report: `plans/261201-1100-whats-up-follow-ups/reports/cook-<date>-vocab-widget-peek-pose.md`.

## Risks

- The vocab widget's timeline must reload when the vocab item's read state changes; it shares the items
  timeline, which already reloads on any store change. Confirm in the code and note it in the report.

## Rollback

Revert the branch.
