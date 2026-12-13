---
title: Plan the local reminders
date: 2026-12-01
summary: Brainstormed and planned on-device reminders (active-use interval and time of day) shown as popup plus one list/widget row.
---

# Plan the local reminders

## What happened
Ticket `docs/tickets/local-cron.md` asks for reminders the user sets on the Mac, e.g. "look 6 m away" every
20 minutes of use. Brainstorm report: `plans/reports/brainstorm-261201-1846-local-reminders.md`. Plan:
`plans/261201-1150-local-reminders/` (4 phases, 28 tasks, validated, 0 failed claims).

Key finding from the code: `ItemStore.replaceAll` drops every item the server does not return, and
`markRead`/`delete`/`drain` all go through `enqueue` into the server queue. A local item needs both paths
short-circuited.

## Decision
- Fired reminders are `Item`s with id `local-reminder-<uuid>`, kind `notification`, inside `ItemStore`;
  kept through full sync, read/delete applied locally, never queued. Definitions in `reminders.json`.
- Two schedules: active-use interval and one time of day with weekdays. No cron syntax.
- One row per reminder, refreshed on each fire; popup goes through `PopupPolicy`.
- Break threshold (default 5 min) and catch-up window (default 60 min) are global and editable in a new
  "Nhắc nhở" Settings tab. `Item.popupKey` gives reminders their own popup toggle.
- Rejected: launchd + CLI publish through the server (cannot measure active use, fires on every Mac).

## Next steps
- Phase 1 opens with a spike: does `CGEventSource.secondsSinceLastEventType` work inside App Sandbox?
  If not, break detection falls back to lock/sleep only.
- Open: the operator answered "có thể chọn ngày nhắc" to the times-per-day question; read as weekday choice.

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.
