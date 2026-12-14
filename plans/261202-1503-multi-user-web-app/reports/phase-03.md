# Phase 3 report: Worker accounts, sessions and API

Date: 2026-12-13. Status: done. Nothing committed, nothing deployed.

## Built

- **Credentials (`auth.rs`, `lib.rs`).** `Role` is replaced by `Credential {Publish, Device, Session, None}`
  per route and a resolved `Caller {Publish, Device{user, token_hash}, Session{user, token_hash}}`.
  `CLIENT_TOKEN` is no longer read. With an `Authorization: Bearer` header, the token is compared with
  `PUBLISH_TOKEN` in constant time. An unset or empty secret reads as empty and never matches. Any other
  token is hashed and looked up with `device_user`. Without that header, the `wu_session` cookie is hashed
  and looked up with `web_session_user`. Only SHA-256 hex goes to the database (`sha2`).
- **Order in `handle`.** The request is routed (pure). A `None` route (`/account/register`, `/api/login`) is
  dispatched at once, after the Origin check. Every other request first resolves the caller, and with no
  valid credential it gets 401, unknown paths included. Then it gets 404/405 for unknown paths and 403 for
  a credential of the wrong kind or a write under `/api/` without `Origin == WEB_ORIGIN`. An empty
  `WEB_ORIGIN` never matches.
- **Tokens and codes.** `new_token(fill)` makes 32 bytes, base64url without padding. `new_code(fill)` makes
  6 digits from a `u32` by rejection sampling (draws `>= 4,294,000,000` are redrawn). `code_hash` is
  `sha256(user_id:code)`. Both take an injected `fill: FnMut(&mut [u8]) -> Result<(), E>`. The real one,
  `auth::random_fill`, calls `crypto.getRandomValues` through `web_sys::Crypto`. Codes last 5 minutes, and
  sessions last 30 days (`Max-Age=2592000`).
- **Cookie.** `wu_session=<token>; HttpOnly; Secure; SameSite=Lax; Path=/; Max-Age=2592000`. Logout sets
  the same attributes with an empty value and `Max-Age=0`.
- **User scoping (`supabase.rs`).** `UserId` can only be built by `UserId::parse` (UUID check).
  `user_path(table, &UserId, query)` is the only builder of client paths. It always starts
  `<table>?user_id=eq.<id>`. Every `items` and `events` read and update in `items.rs` and `events.rs` goes
  through it, including the `GET /items` seq read, the `GET /events` item embed and the dedupe lookup.
- **Publishing.** `POST /items` looks up the owner (`users?is_owner=is.true`) and inserts with that
  `user_id` and `on_conflict=user_id,dedupe_key`.
- **`account.rs`.** Contains register, `/me`, `/me/login-code`, `DELETE /me/device` and
  `POST /items/{id}/known`, plus `normalize_email` (trim, lowercase, `^[a-z0-9._%+-]+@gmail\.com$`, at most
  254 bytes) and `user_id_by_email`.
- **`web.rs`.** Contains `Me`, `WebUser::load`, `require_admin(&WebUser) -> Option<Result<Response>>`
  (`403 forbidden`), `needs_origin`, `origin_allowed`, login, logout, me, store, library, words, known, and
  admin.
- **`vocab.rs`.** The log line is `vocab.tick status=<s> sent=<n> exhausted_today=<n> not_due=<n>`. Any
  other answer shape logs `vocab.tick status=unknown`.
- **`wrangler.toml`.** Adds the vars `WEB_ORIGIN = ""` and `SUPABASE_PUBLISHABLE_KEY = ""` (phase 7 sets the
  values), plus `[assets] directory = "../../web"` with `run_worker_first` listing every Worker path, so a
  file in `web/` can never shadow an API path.
- **`Cargo.toml`.** Adds `sha2 = "0.10"` and `web-sys = { version = "0.3", features = ["Crypto"] }`. As a
  result, the root `Cargo.lock` gained `sha2` and its dependencies (+67 lines).
- **`packs.rs`.** The only change is `raw_json` becoming `pub(crate)`, so `web.rs` can pass JSON through.
  No handler body changed.

## Routes as implemented

| Route | Credential | Answers |
|---|---|---|
| `POST /items` | publish | 201 `{id}` / 200 existing `{id}`; owner's `user_id`; 400 invalid envelope |
| `GET/POST /packs`, `GET/PATCH /packs/{slug}`, `POST /packs/{slug}/import` | publish | unchanged handlers |
| `GET /items`, `GET /events`, `PATCH/DELETE /items/{id}` | device | as before, caller's rows only |
| `POST /items/{id}/known` | device | 204; 404 `not_found` (`item_mark_known` false) |
| `POST /account/register` | none | 201 `{device_token, email, signal_topic, supabase_url, supabase_publishable_key}`; 400 `invalid_body`, `invalid_email`, `invalid_device_name`, `invalid_code`; 409 `email_taken` |
| `GET /me` | device | 200 `{email, signal_topic, supabase_url, supabase_publishable_key}` |
| `POST /me/login-code` | device | 200 `{code, expires_at}` (`login_code_issue` replaces the previous code) |
| `DELETE /me/device` | device | 204 |
| `POST /api/login` | none + Origin | 204 + `Set-Cookie`; 400 `invalid_code` for every failure; 400 `invalid_body` |
| `POST /api/logout` | session + Origin | 204, cookie cleared, `web_session_end` |
| `GET /api/me` | session | `{email, is_admin, vocab_enabled, interval_minutes, timezone}` |
| `PATCH /api/me` | session + Origin | 200 with the new `/api/me` body; 400 `invalid_settings` (+`message`) on `22023` |
| `GET /api/store` | session | `store_list` passed through |
| `GET /api/store/{slug}` | session | `store_pack`; 404 `not_found` on null |
| `POST /api/library/{pack_id}` | session + Origin | 204; 404 `not_found`; 402 `not_for_sale` |
| `PUT /api/library/{pack_id}` | session + Origin | body `{enabled}`; 204; 404 `not_found` (`22023`) |
| `GET /api/words?filter=recent\|known` | session | `user_words`; 400 `invalid_filter` |
| `POST /api/known` | session + Origin | body `{pack_id, word}`; 204; 404 `not_found` |
| `DELETE /api/known/{pack_id}/{word}` | session + Origin | `word` percent-decoded; 204; 404 `not_found` |
| `GET /api/admin/users` | session + admin | `admin_users()` |
| `GET /api/admin/packs` | session + admin | `pack_list()` (counts via `pack_counts`) merged with `description`, `price_vnd` |
| `PATCH /api/admin/packs/{slug}` | session + admin + Origin | only `description`, `price_vnd` (else 400 `invalid_patch`); `pack_update`; 200 pack; 404 `not_found`; 400 `invalid_patch` (+`message`) |

All other paths get 401 without a valid credential, then 404 or 405. A valid credential of the wrong kind
gets 403 `forbidden`. A failed upstream call gets 502, as before.

## Deviations and why

1. **`POST /vocab/words` stays removed (404).** The API table lists it under the publish token "as today",
   but today it is already gone, and a test (`the_removed_vocab_words_endpoint_is_404`) pins that. Adding it
   back would be new scope.
2. **Extra 400 codes on register and login: `invalid_body` (body is not JSON of the expected shape) and
   `invalid_device_name`.** `device_name` must be 1 to 100 characters without control characters. The table
   names no code for these boundary failures. Emails are also capped at 254 bytes.
3. **A code sent with an email that has no account is ignored, and the account is created.** `account_register`
   creates the user first, and the Worker cannot hash the code without a user id.
4. **The Worker looks up the user id by email before hashing a code** (`users?email=eq.…`). The hash is
   `sha256(user_id:code)`, so `/api/login` and register-with-code need the id first. An unknown email gives
   the same 400 `invalid_code` as every other failure.
5. **A missing `PUBLISH_TOKEN` secret now reads as empty, so it never matches, instead of failing every
   request with 500.** This avoids recreating the `CLIENT_TOKEN` failure mode for device and web routes.
6. **`PATCH /api/me` answers 200 with the new state** rather than 204, so the web needs no second GET.
7. **`GET /api/admin/packs` makes two calls** (`pack_list` plus a `language_packs` select of `slug,description,price_vnd`).
   `pack_list` carries the counts but not the price and description the admin page edits.
8. **`WebUser` holds only the `users` row (`me`), not the id.** The id field was unused, and keeping it
   failed the warning-free build. `require_admin(&WebUser)` keeps the shape the pack-import follow-up expects.
9. **`run_worker_first` in `[assets]`.** This is how "asset paths never shadow API paths" is enforced:
   Cloudflare otherwise serves a matching static file before the Worker runs.
10. **Until the contract migration runs, the global `unique (dedupe_key)` still exists.** A publish whose
    `dedupe_key` collides with another user's item raises `23505` (502). Only the owner publishes, so this
    is theoretical until then.

## Build evidence

- `cargo build -p os-widget-worker --target wasm32-unknown-unknown --release`: passes with no warnings.
- `cargo clippy -p os-widget-worker --target wasm32-unknown-unknown --release`: clean. `cargo fmt` was applied.
- `cd crates/worker && worker-build --release`: exit 0 (`index.js 25.2kb`). `worker-build` does not read
  `[assets]`.
- `npx wrangler@4 deploy --dry-run` in `crates/worker` (4.173.1, no upload) **fails as expected because
  `web/` does not exist yet**, with this message:
  `The directory specified by the "assets.directory" field in your configuration file does not exist: /Users/onedayin20902/personal/os-widget/web`.
  Phase 4 creates `web/`. A dry-run of a scratch copy of the same `wrangler.toml` pointed at an empty
  temporary directory passed. It accepted `run_worker_first` and listed the bindings `SUPABASE_URL`,
  `WEB_ORIGIN` and `SUPABASE_PUBLISHABLE_KEY`.

## Existing unit tests that break (`cargo test -j 2 -p os-widget-worker`, not fixed)

The test target **no longer compiles**, so no worker test runs natively until these are rewritten:

| File | Test | Why |
|---|---|---|
| `src/auth.rs` | whole module: `publish_token_gives_publish_role`, `client_token_gives_client_role`, `bearer_scheme_is_case_insensitive`, `missing_header_is_rejected`, `malformed_header_is_rejected`, `unknown_token_is_rejected`, `empty_secret_never_matches`, `equal_secrets_match_nothing` (and the `classify_header` helper) | `Role` is gone; `classify` takes two arguments and returns `Bearer` |
| `src/lib.rs` | `only_publishing_and_packs_need_the_publish_token` | `Route::role` and `Role` are gone (now `credential()` / `Credential`) |
| `src/items.rs` | `active_items_path_quotes_and_encodes_time` | `active_items_path` now takes the `UserId` first |

With only those removed, in a scratch copy outside the repo, 39 tests pass and 2 fail at run time:

| File | Test | Why |
|---|---|---|
| `src/vocab.rs` | `tick_line_has_the_status_and_never_the_word` | answers without `sent`/`exhausted_today`/`not_due` now log `status=unknown`; the line also carries the counts |
| `src/vocab.rs` | `tick_line_survives_an_unexpected_answer` | `{"status":"a b\nc"}` without counts now logs `status=unknown`, not `status=a?b?c` |

`constant_time_eq_compares_length_and_bytes` (auth) and every other existing test still pass. The new code
was also checked with throwaway assertions in that scratch copy, and none were added to the repo. The checks
covered base64url length and alphabet, rejection sampling, `sha256_hex`, the email rule, cookie parsing,
`classify` with an empty secret, the exact `Set-Cookie`, Origin matching, the new routes and `user_path`.

## Unresolved questions

- Should `POST /vocab/words` really come back (deviation 1)? The table's "as today" conflicts with the code
  and tests.
- The phase 4 web pages should expect `PATCH /api/me` to answer 200 with the body (deviation 6), and should
  expect the extra 400 codes `invalid_body`, `invalid_device_name` and `invalid_filter`.

## Follow-up: device timezone (2026-12-13, owner decision)

`GET /me` (device) also returns `timezone`. New device route `PATCH /me` with body `{timezone}` calls
`user_update_settings` and answers like `GET /me`; 400 `invalid_body`, 400 `invalid_settings` for an unknown
timezone. wasm release build and clippy pass.
