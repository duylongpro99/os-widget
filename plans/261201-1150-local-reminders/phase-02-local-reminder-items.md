---
phase: 2
title: "Local reminder items in the store"
status: done
priority: P2
effort: "3h"
dependencies: []
---

# Phase 2: Local reminder items in the store

## Goal

`ItemStore` can hold items that exist only on this Mac: a fire upserts one row per reminder and announces it
to the popup; full sync keeps these rows; read and delete apply to them directly and never reach the server
queue.

## Context (verified)

- `ItemStore.replaceAll` replaces `items` with the server list, dropping everything else
  (`Store/ItemStore.swift:139`). The sync engine calls it after `GET /items` (`Sync/SyncEngine.swift:328`).
- `markRead`, `markUnread`, `delete` and `drain` all go through `enqueue` (`ItemStore.swift:159-243`); the
  engine sends `store.queue` (`SyncEngine.swift:254`).
- `apply(events:)` only touches ids found in events, so local ids are safe there.
- The popup observes `store.announcement` only (`App/Popup/PopupController.swift:62`); `announce` bumps the
  serial (`ItemStore.swift:149`).
- `notification` body is `{ "text": "<markdown>" }` (architecture §3.2) and already renders in popup, list
  and widget.

## Files to Create / Modify

- Modify: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Store/ItemStore.swift`
- Modify: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Model/Item.swift` (`isLocal`, `popupKey`, id prefix)
- Modify: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Popup/PopupPolicy.swift` (check `popupKey`)
- Create: `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/LocalReminderItemTests.swift`

## Design

- `Item.localReminderPrefix = "local-reminder-"`; `Item.isLocal` is `id.hasPrefix(prefix)`. Server ids are
  UUIDs, so they never match.
<!-- Updated: Validation Session 1 - reminders get their own popup toggle -->
- `Item.popupKey` is `"reminder"` for local items and `kind` otherwise. `PopupPolicy.suppressReason` checks
  `settings.isEnabled(kind: item.popupKey)` instead of `item.kind` (`Popup/PopupPolicy.swift:83`), so the
  `notification` toggle no longer silences reminders and the `reminder` toggle silences only them.
- `ItemStore.fireReminder(id: UUID, title: String, text: String)`: builds or replaces the row
  `local-reminder-<uuid>` with `kind: "notification"`, `source: "Nhắc nhở"`, `priority: "normal"`,
  `body: {"text": text}` (nil when empty), `createdAt: now`, `readAt: nil`, `deletedAt: nil`,
  `expiresAt: nil`; saves; then `announce([row])`.
- `ItemStore.removeReminderItem(id: UUID)`: drops the row entirely (reminder deleted in Settings).
- `ItemStore.updateReminderItem(id:title:text:)`: changes title and text of an existing row in place without
  changing read state or order (reminder edited in Settings).
- `replaceAll` keeps every `isLocal` item from the current list and appends it after the server items.
- `enqueue`: for a local item apply the change to `items` directly (read sets `readAt`, unread clears it,
  delete sets `deletedAt`), save, and return without touching `queue`. `drain` then works unchanged because
  it calls `enqueue`.

## Tasks & Steps

- [x] Add `Item.localReminderPrefix`, `isLocal` and `popupKey`; switch `PopupPolicy` to `popupKey`.
- [x] Add `fireReminder`, `updateReminderItem`, `removeReminderItem`.
- [x] Keep local items in `replaceAll`.
- [x] Short-circuit `enqueue` for local items.
- [x] Tests: fire creates one row and an announcement; a second fire replaces it (still one row, newest,
   unread, new serial); `replaceAll` with an empty list keeps the row; `markRead`/`delete`/`drain` of a
   widget inbox action on the row leave `queue` empty and change the row; after delete a new fire brings the
   row back unread; `updateReminderItem` keeps read state; `removeReminderItem` removes it; the row survives a
   reload from `store.json`; `StoreReader` (widget) sees it; `PopupPolicy` shows a reminder with `notification`
   disabled and suppresses it (`reason=kind`) with `reminder` disabled; existing `PopupPolicyTests` pass.

## Verification

- `cd apps/macos/OSWidgetKit && swift test --filter LocalReminderItemTests`
- `swift test` (whole package), in particular `StoreApplyTests`, `QueueTests`, `ActionInboxTests`.

## Risk Assessment

- Another path that sends actions without `enqueue`: none found today (`SyncEngine` reads only `queue`). If
  a future path appears, a local id reaching the Worker gets 404 and is dropped (architecture §4.1), so the
  failure is harmless.
