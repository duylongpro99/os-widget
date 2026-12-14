---
phase: 5
title: "macOS account link and per-user signal"
status: pending
priority: P1
effort: "9h"
dependencies: [3]
---

# Phase 5: macOS account link and per-user signal

## Goal

The app links to an account through the web (no token typing), keeps the device token in the Keychain,
unlinks, learns its `signal_topic`, `translation_lang` and Supabase URL/key from `GET /me`, and listens to its
own broadcast topic. Settings asks only for the Worker URL. <!-- Updated: Red Team 2026-12-02 - owner decision: only Worker URL -->

## Context

- Keychain: `OSWidgetKit/Sources/OSWidgetKit/Config/KeychainTokenStore.swift` (service `local.oswidget.app`,
  account `client-token`, `kSecAttrAccessibleAfterFirstUnlock` at `:49`).
- Supabase URL and key: `Config/AppConfig.swift` (`supabaseURL`, `supabasePublishableKey` in `UserDefaults`).
- Settings UI token field: `apps/macos/App/Settings/SettingsWindow.swift:139`; `SettingsModel.token` `:82`,
  read `:98`, `save()` writes the Keychain at `:106-116`.
- URL scheme `whatsup` registered (`apps/macos/project.yml:47-49`); `AppDelegate.application(_:open:)`
  (`apps/macos/App/AppDelegate.swift:52-56`) handles only item links. A `whatsup://link` callback can arrive
  there instead of the auth session (browser finished outside the session, or the app relaunched).
- Realtime: `Sync/RealtimeSignal.swift` (`channelTopic` `:21`, `join` `:53-57`, `classify` `:90-101`).
- Credentials read per call: `apps/macos/App/SyncWiring.swift:65-84`, `:177-182`.
- API client: `Sync/APIClient.swift:78-116`.

## Files

- Create: `OSWidgetKit/Sources/OSWidgetKit/Config/AccountLink.swift` (PKCE verifier/challenge, state, link URL,
  callback parsing, redeem request/response types)
- Create: `apps/macos/App/Settings/AccountLinker.swift` (single shared instance; `ASWebAuthenticationSession`
  with callback scheme `whatsup`, presentation anchor, pending verifier/state with a 10-minute expiry, redeem,
  Keychain save)
- Modify: `apps/macos/App/AppDelegate.swift` (route `whatsup://link` to the shared `AccountLinker`)
  <!-- Updated: Red Team 2026-12-02 - link callback outside the auth session -->
- Modify: `Config/KeychainTokenStore.swift` (new items use `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`;
  saving a linked token deletes then adds, because `SecItemUpdate` at `:42` keeps the old accessibility)
  <!-- Updated: Red Team 2026-12-02 - Keychain ThisDeviceOnly -->
- Modify: `Config/AppConfig.swift` (Supabase values written from `/me`; existing values stay until replaced)
- Modify: `Sync/APIClient.swift` (`redeemLink`, `getMe`, `unlinkDevice`)
- Modify: `Store/StoreFile.swift` (optional `account` key: `translationLang`, `signalTopic`; no version bump,
  older builds ignore it)
- Modify: `Store/ItemStore.swift`, `Store/StoreReader.swift` (read/write `account`)
- Modify: `Sync/RealtimeSignal.swift` (topic `realtime:u:<signal_topic>`, `config.broadcast`, classify
  `broadcast` events: `signal` → change, `settings` → settings changed)
- Modify: `Sync/SyncEngine.swift` (fetch `/me` on start, on full reconcile and on a settings signal; store it)
- Modify: `apps/macos/App/SyncWiring.swift` (topic from store; restart Realtime when it changes)
- Modify: `apps/macos/App/Settings/SettingsWindow.swift` (only "URL Worker" plus "Liên kết tài khoản" /
  "Huỷ liên kết" with linked email; token, Supabase URL and key fields removed)
- Create tests: `AccountLinkTests.swift`, `MeSyncTests.swift`; modify `RealtimeSignalTests.swift`,
  `APIClientTests.swift`, `ConfigTests.swift` (Supabase values from `/me`, Keychain accessibility attribute),
  new `LinkCallbackRoutingTests.swift` (pure routing helper used by `AppDelegate`)

## Tasks & Steps

1. [ ] `AccountLink`: 32-byte verifier and state (`SecRandomCopyBytes`), challenge = base64url(SHA-256)
   (CryptoKit), URL `<workerURL>/link.html?challenge=…&state=…`; callback accepted only when scheme `whatsup`,
   host `link`, `state` equal, `code` non-empty.
2. [ ] `AccountLinker`: `NSApp.activate()` before `start()`; start the session
   (`prefersEphemeralWebBrowserSession = false` so the Clerk session in the browser is reused), parse callback
   (from the session or from `AppDelegate`, whichever arrives first; the pending state is consumed once), `POST /link/redeem {code, verifier, device_name:
   Host.current().localizedName}`, save `device_token` in Keychain, save `signal_topic` and the Supabase URL and
   key, trigger a full sync. A callback with no pending state, an expired one or a state mismatch shows a
   visible error ("Liên kết đã hết hạn, hãy thử lại") and redeems nothing.
   The Keychain item keeps service and account names so no migration is needed.
3. [ ] "Huỷ liên kết": `DELETE /me/device` (best effort), delete the Keychain item, clear `account`, items
   and cursor in the store (a different account must not inherit the previous items).
4. [ ] Realtime join on the user topic; without a topic, no socket (polling still runs).
5. [ ] `/me` sync writes `account` and the Supabase URL/key in `AppConfig`; a changed `translationLang`
   reloads widgets (Widget reload policy as today); a changed `signal_topic` (rotated after another device was
   revoked) restarts Realtime on the new topic. <!-- Updated: Red Team 2026-12-02 - topic rotation and /me config -->
6. [ ] 401 from any device call shows "Máy này chưa liên kết hoặc đã bị huỷ liên kết" in the existing sync
   status surface and the Settings button switches to "Liên kết tài khoản".
7. [ ] Tests: PKCE vector (RFC 7636 appendix B), callback rejection cases, join message for broadcast,
   classify `signal`/`settings`/other, `/me` decoding (incl. Supabase fields), store round-trip with and without
   `account`, unlink clears items and cursor, callback routing (pending + match → redeem; none, expired or
   mismatch → error; second callback ignored), Keychain add uses `ThisDeviceOnly`.

## Verification

- `cd apps/macos/OSWidgetKit && swift test`
- `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget build`
- Against `wrangler dev` + local Supabase: link, see the device on the web page, receive an item published
  with the publish token (owner account), see the Realtime signal arrive on the user topic; unlink and see the
  device gone from the web page.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| `ASWebAuthenticationSession` from an `LSUIElement` app has no window anchor | session fails to start | Anchor to the Settings window (linking is started there). |
| Another app claims `whatsup://` | callback lost | Session receives its own callback; PKCE makes a stolen code useless (decision). |
| Store `account` key confuses older builds | decode issue | `StoreFile` already decodes leniently and ignores unknown keys; covered by a test. |

## Rollback

Install the previous app build together with the phase 7 rollback (previous Worker, restored `CLIENT_TOKEN`
secret) and paste the old client token. <!-- Updated: Red Team 2026-12-02 - rollback consistent with phase 7 -->
