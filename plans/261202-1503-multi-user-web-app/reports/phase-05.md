# Phase 5 report: macOS account and per-user signal

Date: 2026-12-13. Status: done. Nothing committed, nothing installed. The Keychain and `UserDefaults` on
this Mac were not touched.

## Built

- **`Config/Account.swift` (new).** `Account {email?, signalTopic}` is stored under the JSON keys `email`
  and `signal_topic`. `email` is optional because `/me` returns null for the owner until `owner_bind`.
  `Account.normalizeEmail` trims, lower-cases and accepts only `^[a-z0-9._%+-]+@gmail\.com$` of at most
  254 bytes, which is the Worker's `normalize_email`. The file also has `RegisterRequest` (`email`,
  `device_name`, `code`; the name is cleaned to 1 to 100 characters without control characters),
  `RegisterResponse`, `MeResponse`, `LoginCode {code, expires_at}` and
  `RegisterError {invalidEmail, emailTaken, invalidCode, api(APIError)}`.
- **`APIClient`.**
  - `register(workerURL:request:)` sends no bearer token. It maps 201, 409 `email_taken`,
    400 `invalid_email` and 400 `invalid_code` from the `{"error": …}` body.
  - `getMe()` expects 200. `loginCode()` expects 200 and decodes `expires_at` with `ServerJSON`.
    `unlinkDevice()` expects 204.
  - `send` now delegates to a private `perform(base:token:…)`, so register shares the transport,
    timeout and throttling handling.
- **`KeychainTokenStore.save`.** It deletes the old item, then adds a new one with
  `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`. The service and account names are unchanged, and an
  empty token still deletes.
- **`AppConfig.storeSupabase(url:publishableKey:)`.** It writes only values that changed, so no needless
  `UserDefaults` notification goes out. It ignores a URL that `parseServerURL` rejects and an empty key.
- **Store.** `StoreFile` has an optional `account` key. The version stays at 1, and a bad value decodes as
  `nil` instead of failing the file. `ItemStore` adds:
  - `account`;
  - `setAccount(_:)`, which saves only on a change;
  - `clearAccount()`, which drops the account, the server items, the queue, the cursor and
    `lastFullSyncAt`, and keeps local reminder rows.
- **`RealtimeSignal`.**
  - Topic: `PhoenixMessage.channelTopic(signalTopic:)` gives `realtime:u:<topic>`.
  - Join: `join(topic:ref:)` sends `config.broadcast {ack:false, self:false}`, `presence {key:""}`,
    `postgres_changes: []` and `private:false`.
  - Classification: `classify(_:topic:joinRef:)` treats `broadcast` with `payload.event == "signal"` on
    the joined topic as `.change`. The old `postgres_changes` case is gone.
  - Topic reading: the actor takes a `topic` closure, read before every connect. Without a topic it logs
    `realtime.state not_configured` and opens no socket.
- **`SyncEngine`.**
  - When `/me` runs: the first round, every round with a full `GET /items`, and the first round after
    `settingsChanged()` end with `GET /me`.
  - Results: the account goes to the store, and the Supabase values go to `AppConfig` through a new
    optional `config:` init parameter.
  - 401: a 401 from any call in a round sets the store account to `nil`.
- **`SyncStatus`.** `authFailed(401)` reads "Máy này chưa liên kết hoặc đã bị huỷ liên kết". Other codes
  keep "Token sai (lỗi N)".
- **`SyncWiring`.**
  - Realtime topic: the runtime keeps the account's topic in a `Mutex`-backed `SignalTopic` that the
    socket reads on every connect. It observes `store.account` with `withObservationTracking`. When the
    topic changes, it stops Realtime and starts it again only if a topic exists.
  - New statics: `SyncWiring.api`, `SyncWiring.settingsChanged()` (link and unlink change the Keychain,
    which posts no notification) and `SyncWiring.makeAPIClient(config:tokenStore:)` (shared by the
    runtime and Settings).
- **Settings "Kết nối" tab.** The section "Máy chủ" has the Worker URL and "Lưu". The token, Supabase URL
  and key fields are gone. The section "Tài khoản" has three states:
  - **Not linked:** a "Gmail" field and the button "Liên kết máy này".
    - The email is checked locally first, with the same rule as the Worker.
    - On 409 `email_taken`, the line "Gmail này đã có tài khoản. Nhập mã từ máy Mac đã liên kết." and a
      code field appear, and the same button retries with the code. Editing the email hides the code field
      again.
    - `invalid_email`, `invalid_code` and network or other failures show inline red errors.
    - On success: the token is saved to the Keychain, the Worker URL and the Supabase values are saved,
      the store is cleared, the account is set and a sync runs.
  - **Linked:** the email, "Mã đăng nhập web" (opens `LoginCodeView`) and "Huỷ liên kết". The linked state
    is `store.account != nil`, so a 401 switches Settings to the not-linked state.
  - **Huỷ liên kết:** `DELETE /me/device` (best effort), then the Keychain item is deleted, `clearAccount()`
    runs and a sync is triggered.
- **`LoginCodeView.swift` (new).** A window that asks for a new code each time it opens. It shows:
  - the code in 44 pt monospaced digits ("123 456");
  - "Hết hạn sau m:ss", updated every second, or "Mã đã hết hạn";
  - "Sao chép", which copies the code without the space and is disabled once the code expires;
  - "Lấy mã mới".

  A 401 shows the not-linked text and triggers a round, so the status and Settings follow.
- **Status menu.** The item "Mã đăng nhập web…" appears above "Cài đặt…" while `store.account != nil`.

## Deviations and why

1. **`Sync/SyncStatus.swift` was edited, although the phase Files list does not include it.** The required
   401 text lives in `SyncStatus.message`. That message is shown by both the status menu and the item
   list, so that is the only place to change it. It sits under `apps/macos/`, which this plan owns, and no
   parallel phase touches it.
2. **`Store/StoreReader.swift` is unchanged.** It decodes through `StoreFile`, so it already tolerates the
   new key. The widget has no use for the account, so exposing it in `StoreContents` would add unused API.
3. **A 401 clears only the account, not the Keychain token or the items.** The phase asks only that the
   status and Settings switch. Deleting the token on a 401 could not be undone. For example, the owner's
   Mac would lose its token if the Worker were deployed before phase 7 inserted the owner device. Once the
   server accepts the token again, the next `/me` restores the linked state. Linking again calls
   `clearAccount()` before it stores the new account, so another account never inherits items.
4. **Linking a Mac always clears the synced items, the queue and the cursor before it stores the new
   account,** even when it links again to the same email. That costs one full `GET /items`, but it
   guarantees the invariant above without tracking which account the items came from.
5. **`GET /me` runs at the end of a round, not at the start.** In the first round and in reconcile rounds
   it then costs one request, not two. Realtime learns the topic a moment later, and the join signal
   triggers a catch-up anyway.
6. **When the Mac has no token at all (never linked or just unlinked), the status stays "Chưa cấu hình
   máy chủ" (`notConfigured`).** The not-linked text appears only on an actual 401, as the phase states.
7. **The join payload also sends `presence {key:""}` and `postgres_changes: []`.** The phase names only
   `config.broadcast`. These fields complete the config that Supabase clients send.
8. **The `ServerCredentials.clientToken` and `SyncSettings.clientToken` names were kept** to keep the diff
   small. They now hold the device token.

## Build evidence

- `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget build`
  ends with `** BUILD SUCCEEDED **`. Grepping the build output for `error:` and `warning:` finds nothing.
- Baseline before the change (a `git archive HEAD` copy of `OSWidgetKit`, run with `swift test`):
  519 tests in 46 suites pass.

## Existing Swift tests that break (`swift test` in `apps/macos/OSWidgetKit`, not fixed)

**The test target no longer compiles** because of `RealtimeSignalTests.swift`. Its tests use
`PhoenixMessage.channelTopic` (now a function), `join(ref:)` (now `join(topic:ref:)`),
`classify(_:joinRef:)` (now with `topic:`), the `RealtimeSignal(connect:)` init (now with `topic:` first),
and `postgres_changes` frames. All 15 tests in that file break:

- `joinEncodesTheChannelAndTheInsertSubscription`
- `heartbeatEncodesPhoenixTopicAndEmptyPayload`
- `messagesRoundTrip`
- `classifiesReceivedMessages`
- `socketURLCarriesTheKeyAndProtocolVersion`
- `backoffDoublesUpToSixtySecondsAndResets`
- `joinAndEachChangeEmitASignalButHeartbeatRepliesDoNot`
- `aClosedSocketIsOpenedAgain`
- `aHeartbeatWithoutReplyReopensTheSocket`
- `aRefusedJoinReopensTheSocket`
- `stopClosesTheSocketAndDoesNotReconnect`
- `theTwentyFirstOpeningWithinAnHourWaitsForASuccessfulSync`
- `openingsOlderThanAnHourLeaveTheWindow`
- `missingSettingsOpenNoSocket`
- `liveJoinAndInsert`

With only that file removed, in a scratch copy outside the repo, 504 tests in 45 suites run and 15 fail.
All 15 are in `SyncEngineTests.swift`. The fake server does not expect the new `GET /me`, so the request
lists, request counts, statuses and announcements differ:

- `firstSyncFetchesItemsOnlyAndAnnouncesNothing`
- `fullPagesAreFollowedWithTheLastSeq`
- `newItemsOfEveryPageAreAnnouncedOnceAtTheEndOfTheRound`
- `aShortPageEndsTheFetch`
- `roundsNeverOverlap`
- `offlineThenOnlineBringsEveryMissedItemOnce`
- `retriesBackOffAndResetAfterSuccess`
- `eachFailedTrialDoublesThePauseUpToFifteenMinutesAndSuccessStartsOver`
- `aRefusedTokenBlocksTriggersUntilAThirtyMinuteTrialOrASettingsChange`
- `tryingAgainNowRunsTheTrialAtOnce`
- `queueIsSentBeforeTheFetch`
- `notFoundIsDroppedAndServerErrorIsKeptForTheNextRound`
- `successAfterAFailureLogsEachStateChange`
- `reconcileRunsAfterTheEventFetchOnceSixHoursPassed`
- `requestedReconcileRunsOnTheNextRound`

Every other existing test passes: `APIClientTests`, `ConfigTests` (the Keychain tests included),
`StoreApplyTests`, `StoreReaderTests`, `SyncStatusTests` and `SyncSettingsTests`.

## Notes for phase 6

- `APIClient` has a `// MARK: - Account` block and a shared private `perform`. New device calls can use
  `send(method:path:body:)`.
- `SyncEngine` has an `accountDue` step at the end of the round. A known-word call can follow the existing
  queue pattern.
- Settings has its own `Section` per concern inside the "Kết nối" tab's `Form`. The translation picker can
  go in the existing "Từ vựng" tab.

## Unresolved questions

- Should a 401 also delete the Keychain token (deviation 3)? This build keeps it so the change can be
  undone.
- Should "Huỷ liên kết" ask for confirmation? It clears the synced items, and the phase does not ask for a
  dialog.

## Follow-up: owner decisions (2026-12-13)

- A 401 now also deletes the Keychain token (`SyncEngine(onUnauthorized:)`, wired in `SyncWiring`). Safe because
  the deploy adds the owner's old token as an owner device before the new Worker goes live.
- After `GET /me`, the engine sends `PATCH /me {timezone}` when the account's timezone differs from
  `TimeZone.current.identifier`; the status is only logged.
- "Huỷ liên kết" stays without a confirmation.
