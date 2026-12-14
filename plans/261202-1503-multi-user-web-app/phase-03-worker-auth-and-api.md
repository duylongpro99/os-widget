---
phase: 3
title: "Worker accounts, sessions and API"
status: completed
priority: P1
effort: "12h"
dependencies: [2]
---

# Phase 3: Worker accounts, sessions and API

## Goal

The Worker knows who is calling (publish token, device token or web session cookie), registers Macs to
accounts, issues and checks sign-in codes, scopes every client query to the caller, serves the marketplace API,
and serves `web/` as static assets on the same origin. Non-admins get 403 on admin routes.

## Context

- Router with auth before routing: `crates/worker/src/lib.rs` (`handle`, `route`, `Route::role`); it reads
  `CLIENT_TOKEN` with `env.secret(...)?`, so deleting that secret today fails every request.
- `auth::classify`, `constant_time_eq`: `crates/worker/src/auth.rs`.
- Unscoped queries: `items.rs` (`post` with `on_conflict=dedupe_key`, `list`, `patch`, `delete`), `events.rs`.
- Pack routes for the CLI: `crates/worker/src/packs.rs` (publish token; unchanged).
- Cron log: `crates/worker/src/vocab.rs` (`tick_log_line`).
- SQL functions: phase 2.

## Files

- Modify: `crates/worker/src/auth.rs` (credential kinds, SHA-256 hex with `sha2`, cookie parsing)
- Modify: `crates/worker/src/lib.rs` (routes, dispatch, stop reading `CLIENT_TOKEN`)
- Modify: `crates/worker/src/items.rs`, `crates/worker/src/events.rs` (user filter, `user_id` on insert,
  `on_conflict=user_id,dedupe_key`)
- Modify: `crates/worker/src/vocab.rs` (log `vocab.tick status=<s> sent=<n> exhausted_today=<n> not_due=<n>`)
- Create: `crates/worker/src/account.rs` (`/account/register`, `/me`, `/me/login-code`, `DELETE /me/device`,
  `POST /items/{id}/known`)
- Create: `crates/worker/src/web.rs` (`WebUser`, `require_admin`, login, logout, store, library, words, admin)
- Modify: `crates/worker/Cargo.toml` (`sha2`; randomness from `crypto.getRandomValues` via `web-sys` `Crypto`)
- Modify: `crates/worker/wrangler.toml` (`[assets] directory = "../../web"`; vars `WEB_ORIGIN`,
  `SUPABASE_PUBLISHABLE_KEY`)

## API

| Route | Credential | Result |
|---|---|---|
| `POST /items`, `POST /vocab/words`, `/packs*` | publish | as today; items get the owner's `user_id` |
| `GET /items`, `GET /events`, `PATCH/DELETE /items/{id}` | device | as today, only the caller's rows |
| `POST /account/register` | none | body `{email, device_name, code?}` → 201 `{device_token, email, signal_topic, supabase_url, supabase_publishable_key}`; 400 `invalid_email`; 409 `email_taken`; 400 `invalid_code` |
| `GET /me` | device | `{email, signal_topic, supabase_url, supabase_publishable_key}` |
| `POST /me/login-code` | device | `{code, expires_at}`; a new code replaces the previous one |
| `DELETE /me/device` | device | 204 |
| `POST /items/{id}/known` | device | 204; 404 when not the caller's vocab item |
| `POST /api/login` | none | body `{email, code}` → 204 with `Set-Cookie`; 400 `invalid_code` (one code for wrong email, wrong code, expired, used up) |
| `POST /api/logout` | session | 204, cookie cleared, session row deleted |
| `GET/PATCH /api/me` | session | `{email, is_admin, vocab_enabled, interval_minutes, timezone}`; PATCH 400 on `22023` |
| `GET /api/store`, `GET /api/store/{slug}` | session | `store_list`, `store_pack` (404 when null) |
| `POST /api/library/{pack_id}` | session | 204; 404 `not_found`; 402 `not_for_sale` |
| `PUT /api/library/{pack_id}` | session | body `{enabled}`; 204; 404 when not owned |
| `GET /api/words?filter=recent\|known`, `POST /api/known`, `DELETE /api/known/{pack_id}/{word}` | session | words, mark, unmark |
| `GET /api/admin/users`, `GET /api/admin/packs`, `PATCH /api/admin/packs/{slug}` | session + admin | `admin_users()`; packs via `pack_counts()`; PATCH only `description`, `price_vnd` through `pack_update` |

Rules:

- Email: trimmed, lowercased, must match `^[a-z0-9._%+-]+@gmail\.com$`. No verification.
- Device tokens and session tokens: 32 bytes from `crypto.getRandomValues`, base64url without padding; only
  SHA-256 hex leaves the Worker. Login codes: 6 digits from random bytes (rejection sampling, no modulo bias);
  stored as `sha256(user_id:code)`, valid 5 minutes.
- Session cookie: `wu_session=<token>; HttpOnly; Secure; SameSite=Lax; Path=/; Max-Age=2592000` (30 days).
- Every `POST`, `PUT`, `PATCH`, `DELETE` under `/api/` requires `Origin` equal to `WEB_ORIGIN`, else 403.
- `is_admin` = the session user's row has `is_owner`. `require_admin` returns `error(403, "forbidden")`.
- Unknown paths answer 401 to a caller with no valid credential, as today. Asset paths never shadow API paths.

## Tasks & Steps

1. [x] Replace `Role` with route credentials `{Publish, Device, Session, None}` and a resolved caller; remove
   the `CLIENT_TOKEN` read; keep "empty secret never matches".
2. [x] One PostgREST path helper that requires `user_id`; use it in `items.rs` and `events.rs`.
3. [x] `account.rs` and `web.rs` per the table; random generation takes an injected `fill(&mut [u8])`.
4. [x] `wrangler.toml` assets block and vars.
5. [x] Log line in `vocab.rs`.
6. [x] Build gate: `cargo build -p os-widget-worker --target wasm32-unknown-unknown --release` and
   `cd crates/worker && worker-build --release`. Existing unit tests that no longer compile or pass are listed
   in the phase report, not fixed.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| A query misses the user filter | user B sees A's item | Single path helper that cannot build a client query without `user_id`. |
| CSRF on session routes | cross-site write | `SameSite=Lax` plus the `Origin` check on every write. |
| Code guessing across many emails | many 400 on `/api/login` | 5 tries per live code; codes exist only when a Mac asked for one. |
| `[assets]` with the Rust build | deploy error | Checked by `worker-build`; fallback is a separate Pages project on the same origin route. |

## Rollback

Redeploy the previous Worker commit and run the phase 2 down script(s).
