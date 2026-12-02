# Cook report: local reminder items in the store

Branch `feat/local-reminder-items`, worktree `/Users/onedayin20902/personal/os-widget-local-reminder-items`, from main 67f7e31.

## Changes
- `Model/Item.swift`: `localReminderPrefix` ("local-reminder-"), `reminderPopupKey` ("reminder"), `isLocal` (:66), `popupKey` (:69).
- `Popup/PopupPolicy.swift:83`: `suppressReason` checks `item.popupKey` instead of `item.kind`.
- `Store/ItemStore.swift`:
  - `replaceAll` (:142) keeps local items, drops server entries with a local id, and puts local rows after the server items.
  - `fireReminder(id:title:text:)` (:163) upserts the row as an unread notification created now, saves and announces it.
  - `updateReminderItem(id:title:text:)` (:185) edits in place; `removeReminderItem(id:)` (:195) drops the row.
  - `enqueue` (:274) applies read/unread/delete directly to a local row and returns without touching `queue`; `drain` works unchanged.
- `Tests/OSWidgetKitTests/LocalReminderItemTests.swift`: 16 tests covering every case the phase lists, plus a server list that reuses a local id.

## Verification
- `swift test --filter LocalReminderItemTests`: 16 passed.
- `swift test`: 393 tests in 37 suites passed (was 377 in 36). No existing test edited.
- Fail-before, `replaceAll` change reverted: `fullSyncKeepsLocalRowsAndDropsServerOnes` and `serverListCannotReplaceALocalRow` fail (local row lost).
- Fail-before, `enqueue` short-circuit reverted: `readUnreadAndDeleteApplyDirectlyWithoutQueueing` and `widgetActionsOnALocalRowChangeItAndLeaveTheQueueEmpty` fail (local id in `queue`). Both restored.
- `xcodegen generate` and `xcodebuild ... Debug build`: BUILD SUCCEEDED; derived data deleted.

## Deviations and notes
- The row id uses the lowercase UUID (`local-reminder-<lowercase uuid>`), matching the form of server ids; callers pass a `UUID`, so nothing depends on case.
- `fireReminder` also sets `summary` to the text (the model requires a summary).
- `updateReminderItem` does nothing for a reminder that has not fired yet.
- `replaceAll` ignores a server item whose id starts with the local prefix, so the server can never overwrite a local row.
