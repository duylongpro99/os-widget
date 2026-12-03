# Scout: baseline for multi-user, language packs and the enrichment Worker

Date: 2026-12-02. Read-only scan of the repository; facts carry file:line references as of commit 5ba89b9.

## Worker (`crates/worker`)

- Routes (`src/lib.rs:89-116`, dispatch `:55-62`): `POST /items` publish (`items.rs:49`), `GET /items` client
  (`items.rs:123`), `PATCH /items/{uuid}` client (`items.rs:157`), `DELETE /items/{uuid}` client (`items.rs:195`),
  `GET /events?since&limit` client (`events.rs:34`), `POST /vocab/words` publish (`vocab.rs:119`). Non-UUID ids
  return 404 before PostgREST (`lib.rs:105-108`). Wrong method 405, unknown path 404.
- Auth (`lib.rs:37-53`, `auth.rs:20-43`): Bearer token compared in constant time against secrets
  `PUBLISH_TOKEN` and `CLIENT_TOKEN`; empty or equal secrets match nothing. Missing or unknown token 401; wrong
  role 403. `Route::role` at `lib.rs:77-82`.
- Supabase (`supabase.rs`): `rows<T>` (`:15-23`), `rpc<T>` (`:30-35`) through `send` (`:37-74`); var
  `SUPABASE_URL`, secret `SUPABASE_SERVICE_ROLE_KEY`; non-2xx becomes `UPSTREAM_FAILURE` mapped to 502.
- Cron (`lib.rs:31-35`, `vocab.rs:159-164`): calls `rpc/vocab_tick`, logs `vocab.tick status=<s>`, never raises.
- `wrangler.toml`: name `os-widget`, `main = "build/index.js"`, `worker-build --release`, cron `*/5 * * * *`,
  observability on, var `SUPABASE_URL`.
- Tests: inline unit tests only; `cargo test --workspace`. Workspace members: `crates/cli`, `crates/envelope`,
  `crates/worker` (edition 2024).

## Envelope (`crates/envelope`)

- `VocabBody` (`src/vocab.rs:7-24`): `word`, `ipa`, `pos`, `audio_url` (opt), `meanings`, `context` (opt),
  `synonyms`, `antonyms`; `Meaning` (`:26-31`) `definition`, `examples`. `None` serializes as `null`.
- `parse_vocab` (`:36-40`), `check_vocab` (`:44-66`), `parse` (`parse.rs:70-111`), `check` (`parse.rs:161-198`).
- No `deny_unknown_fields` anywhere: unknown keys are dropped, and the Worker stores re-serialized bodies, so a new
  field must be added to `VocabBody` or it is stripped (`crates/worker/src/vocab.rs:196-202` asserts this).
- Tests: `tests/vocab.rs`, `tests/parse.rs`, inline in `src/lib.rs`.

## CLI (`crates/cli`)

- `src/main.rs` (publish, config), `src/ingest/mod.rs` (words and book, batching), `src/ingest/dictionary.rs`
  (Free Dictionary mapping), `src/ingest/book.rs`, `src/ingest/stopwords.rs`.
- Env: `OS_WIDGET_SERVER`, `OS_WIDGET_PUBLISH_TOKEN` (token never a flag). HTTP client `ureq` 3.
- Dictionary: `DEFAULT_URL` English only (`dictionary.rs:13`), `map_entry` (`:63`), `VocabBody` literal (`:94`),
  test helper (`:389`), max 3 meanings, max 6 related, 300 ms gap, retries 1/2/4 s on 429 and 5xx.
- Batches of 25 to `POST /vocab/words` (`ingest/mod.rs:26`, `post_batch` `:72-96`).

## Supabase

- `20261122000000_items_events.sql`: `items` (id, kind, source, priority, title, summary, url, body, dedupe_key
  unique, created_at, expires_at, read_at, deleted_at); `events` (seq identity, type, item_id, created_at);
  trigger `record_item_event`; RLS on, no policies.
- `20261123000000_access_realtime_cleanup.sql`: revokes client roles; `anon` may select `events` (policy
  `using (true)`); `events` in `supabase_realtime`; `purge_old_rows()` scheduled by `pg_cron` at 03:17 UTC.
- `20261124000000_vocab.sql`: `vocab_words` (word pk, entry, origin, added_at, sent_at), `settings`,
  `vocab_upsert` (`:52-83`), `vocab_tick` (`:96-276`), execute for `service_role` only.
- `config.toml`: Postgres 17; seeds `./seed.sql`, which does not exist (effect on `db reset` unverified);
  `[auth.third_party.clerk]` present but disabled.
- Tests: `supabase/tests/vocab_tick.test.sql` (pgTAP, `plan(69)`, `supabase test db`). No coverage of items or
  events grants, the event trigger, `purge_old_rows` or the Realtime publication.
- Deploy: `supabase link`, `supabase db push` (from the vocab milestone plan); not documented in `docs/`.

## macOS app (`apps/macos`)

- XcodeGen `project.yml` (targets `OSWidget`, `OSWidgetWidget`, package `OSWidgetKit`), macOS 26, Swift 6.
- URL scheme `whatsup` already registered (`project.yml:47-49`); deep links `whatsup://item/<id>` in
  `OSWidgetKit/Sources/OSWidgetKit/Widget/DeepLink.swift`.
- Config: `Config/AppConfig.swift` (UserDefaults `workerURL`, `supabaseURL`, `supabasePublishableKey`);
  `Config/KeychainTokenStore.swift` (service `local.oswidget.app`, account `client-token`); settings UI
  `App/Settings/SettingsWindow.swift` (token `SecureField` at line 139).
- Sync: `App/SyncWiring.swift`; `Sync/APIClient.swift` (GET items/events, PATCH, DELETE, Bearer token, 429/503
  backoff); `Sync/RealtimeSignal.swift` (hand-written Phoenix client, topic `realtime:os-widget-events`,
  `postgres_changes` INSERT on `public.events`, socket query `apikey=<publishable key>`); `Sync/SyncEngine.swift`.
- Store: `Store/StoreFile.swift` (`store.json` v1 in the App Group), `Store/ItemStore.swift`,
  `Store/StoreReader.swift` (widget).
- Vocab: `Model/VocabContent.swift` (`init?(json:)` `:52-73`); cards `Cards/VocabCardView.swift`,
  `Cards/Compact/CompactVocabView.swift`, `Cards/ItemDetailContent.swift`; widget `Widget/VocabWidget.swift`,
  `Widget/VocabWidgetView.swift`; popup `App/MenuBar/ExpandedItemCard.swift:96-106`.
- Tests: `swift test` in `apps/macos/OSWidgetKit` (about 40 files). App build: `xcodegen generate`, then
  `xcodebuild -project OSWidget.xcodeproj -scheme OSWidget build`.

## Scripts and docs

- `scripts/acceptance-server.sh`, `acceptance-vocab.sh` (needs `SUPABASE_DB_URL`), `acceptance-menu-bar.sh`,
  `acceptance-widget.sh`, `measure-worker.sh`, `usage-report.sh`, `widget-reload-count.sh`. No deploy script.
- `docs/setup-guide.md`: `cargo test --workspace` (205), `swift test` (207), `wrangler secret put` (119),
  `npx wrangler deploy` (208). Drift: Keychain item name at line 125 differs from code.

## Risks found

1. No user dimension in any table, route or Swift model; `events.seq` is one global cursor.
2. The Worker uses the service role, which bypasses RLS, so per-user scoping must be enforced in Worker queries.
3. Realtime channel is unfiltered and `anon` reads all of `events`.
4. `vocab_upsert` replaces `entry` on re-ingest; only `context` is preserved.
5. Dictionary, stopwords and book extraction assume English.
