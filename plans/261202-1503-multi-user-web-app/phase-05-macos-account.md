---
phase: 5
title: "macOS account and per-user signal"
status: completed
priority: P1
effort: "8h"
dependencies: [3]
---

# Phase 5: macOS account and per-user signal

## Goal

The app registers the Mac to an account by gmail address, keeps the device token in the Keychain, shows the
6-digit web sign-in code on request, unlinks, learns its `signal_topic` and Supabase URL/key from `GET /me`,
and listens to its own broadcast topic. Settings asks only for the Worker URL and the account.

## Context

- Keychain: `OSWidgetKit/Sources/OSWidgetKit/Config/KeychainTokenStore.swift` (service `local.oswidget.app`,
  account `client-token`, `kSecAttrAccessibleAfterFirstUnlock`; `SecItemUpdate` keeps the old accessibility).
- Supabase URL and key: `Config/AppConfig.swift` (`UserDefaults`).
- Settings: `apps/macos/App/Settings/SettingsWindow.swift` (`SettingsModel.token`, `save()` writes the
  Keychain).
- Status menu: `apps/macos/App/MenuBar/StatusMenu.swift`.
- Realtime: `Sync/RealtimeSignal.swift` (`channelTopic`, `join`, `classify`); credentials read per call in
  `apps/macos/App/SyncWiring.swift`; API client `Sync/APIClient.swift`.
- The owner's Mac keeps its current token: phase 7 turns it into an owner device, so `GET /me` succeeds and
  the app shows itself as linked without registering again.

## Files

- Create: `OSWidgetKit/Sources/OSWidgetKit/Config/Account.swift` (email check matching the Worker's rule,
  register request/response, `/me` and login-code types)
- Modify: `Config/KeychainTokenStore.swift` (new items `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`;
  saving a new token deletes then adds; same service and account names)
- Modify: `Config/AppConfig.swift` (Supabase values written from `/me` or register)
- Modify: `Sync/APIClient.swift` (`register`, `getMe`, `loginCode`, `unlinkDevice`)
- Modify: `Store/StoreFile.swift`, `Store/ItemStore.swift`, `Store/StoreReader.swift` (optional `account` key
  `{email, signalTopic}`; no version bump)
- Modify: `Sync/RealtimeSignal.swift` (topic `realtime:u:<signal_topic>`, `config.broadcast`, classify
  `broadcast` `signal` as a change)
- Modify: `Sync/SyncEngine.swift` (fetch `/me` on start and on full reconcile; store it)
- Modify: `apps/macos/App/SyncWiring.swift` (topic from the store; restart Realtime when it changes; no socket
  without a topic)
- Modify: `apps/macos/App/Settings/SettingsWindow.swift` (section "Tài khoản"; token, Supabase URL and key
  fields removed)
- Create: `apps/macos/App/Settings/LoginCodeView.swift` (large code, countdown to expiry, "Lấy mã mới", copy)
- Modify: `apps/macos/App/MenuBar/StatusMenu.swift` (item "Mã đăng nhập web…" when linked)

## Settings "Tài khoản"

- Not linked: field "Gmail", button "Liên kết máy này". On 409 `email_taken`: a code field appears with the
  line "Gmail này đã có tài khoản. Nhập mã từ máy Mac đã liên kết." and the button retries with the code.
  `invalid_email` and `invalid_code` show inline errors.
- Linked: the email, "Mã đăng nhập web" (opens `LoginCodeView`), "Huỷ liên kết".
- "Huỷ liên kết": `DELETE /me/device` (best effort), delete the Keychain item, clear `account`, items and
  cursor (another account must not inherit items).
- 401 from any device call: sync status shows "Máy này chưa liên kết hoặc đã bị huỷ liên kết" and Settings
  switches to the not-linked state.

## Tasks & Steps

1. [x] `Account.swift` and API client calls.
2. [x] Keychain accessibility change.
3. [x] Settings section, `LoginCodeView`, status menu item.
4. [x] `/me` sync and the `account` store key; Supabase values into `AppConfig`.
5. [x] Realtime on the user topic; restart on topic change.
6. [x] Unlink and 401 handling.
7. [x] Build gate: `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme
   OSWidget build`. Existing Swift tests the change breaks are listed in `reports/phase-05.md`.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| Store `account` key confuses older builds | decode issue | `StoreFile` decodes leniently and ignores unknown keys. |
| The code is read off the screen by someone nearby | unwanted web sign-in | Code shown only on request, 5-minute life, one live code. |
| Owner's old token not migrated | 401 after deploy | Phase 7 inserts its hash as an owner device before the app update. |

## Rollback

Install the previous app build together with the phase 7 rollback (previous Worker, restored `CLIENT_TOKEN`).
