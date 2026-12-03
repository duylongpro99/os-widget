---
phase: 3
title: "Worker auth and per-user API"
status: pending
priority: P1
effort: "13h"
dependencies: [1, 2]
---

# Phase 3: Worker auth and per-user API

## Goal

The Worker knows who is calling (publish token, device token or Clerk session), scopes every client query to
that user, serves the web API and the device-link endpoints, and serves `web/` as static assets on the same
origin. Non-admins get 403 on admin routes.

## Context

- Router and auth-before-routing: `crates/worker/src/lib.rs:37-116`; `CLIENT_TOKEN` is read with
  `env.secret(...)?` at `:40-44`, so deleting the secret today would fail every request; `Route::role` `:77-82`;
  `auth::classify` `crates/worker/src/auth.rs:20-35`, `constant_time_eq` `:38-44`.
- Unscoped queries to change: `items.rs` `post` (`on_conflict=dedupe_key` `:91-97`, lookup `:101-108`),
  `list` (`events?select=seq…` `:124-130`, items list after it), `patch` (`:157`), `delete` (`:195`);
  `events.rs:46-55` and the embed `:68-76`.
- Cron logging: `crates/worker/src/vocab.rs:159-164` (`tick_log_line` expects `status`).
- `clerk.rs` from phase 1. SQL functions from phase 2.

## Files

- Modify: `crates/worker/src/auth.rs` (credential kinds; device token hashing with `sha2`)
- Modify: `crates/worker/src/clerk.rs` (remove spike-only code paths)
- Modify: `crates/worker/src/lib.rs` (routes, dispatch, remove `/api/whoami`)
- Modify: `crates/worker/src/items.rs`, `crates/worker/src/events.rs` (user filter; `user_id` on insert)
- Modify: `crates/worker/src/vocab.rs` (log line with counts)
- Create: `crates/worker/src/web.rs` (`WebUser`, `require_admin`, `/api/me`, packs, words, known, devices)
- Create: `crates/worker/src/link.rs` (`/api/link/start`, `/link/redeem`)
- Create: `crates/worker/src/me.rs` (device `GET /me`, `DELETE /me/device`, `POST /items/{id}/known`)
- Modify: `crates/worker/Cargo.toml` (`sha2`; randomness from `crypto.getRandomValues` through the `web-sys`
  `Crypto` feature added in phase 1, not the `getrandom` JS backend, which is absent from `Cargo.lock:306-314`)
  <!-- Updated: Red Team 2026-12-02 - randomness source -->
- Modify: `crates/worker/wrangler.toml` (`[assets] directory = "../../web"`; vars `WEB_ORIGIN`, `CLERK_ISSUER`,
  `CLERK_KID`, `CLERK_PEM_PUBLIC_KEY`, `ADMIN_EMAIL`, `SUPABASE_PUBLISHABLE_KEY`)

## API

| Route | Credential | Result |
|---|---|---|
| `POST /items`, `POST /vocab/words` | publish | as today; items get the owner's `user_id` |
| `GET /items`, `GET /events`, `PATCH/DELETE /items/{id}` | device | as today, only the caller's rows; `seq` from the caller's events |
| `GET /me` | device | `{email, translation_lang, signal_topic, supabase_url, supabase_publishable_key}` (owner decision: the app needs only the Worker URL) <!-- Updated: Red Team 2026-12-02 - /me returns Supabase config --> |
| `POST /items/{id}/known` | device | 204; 404 when not the caller's vocab item |
| `DELETE /me/device` | device | 204, deletes the calling device, then `user_rotate_topic` <!-- Updated: Red Team 2026-12-02 - rotate topic --> |
| `POST /link/redeem` | none | `{device_token, signal_topic, supabase_url, supabase_publishable_key}` or 400 `invalid_link` |
| `GET/PATCH /api/me` | session | settings; PATCH validates via `user_update_settings` (400 on `22023`) |
| `GET /api/packs`, `PUT /api/packs/{id}` | session | published packs with `enabled` and word count; set enabled |
| `GET /api/words?filter=recent\|known` | session | recent = sent in the last 7 days and not known; known list |
| `POST /api/known`, `DELETE /api/known/{pack_id}/{word}` | session | mark / unmark |
| `GET /api/devices`, `DELETE /api/devices/{id}` | session | own devices; 404 for others' ids; delete calls `user_rotate_topic` |
| `POST /api/link/start` | session | `{code}`; body `{challenge}` (43-char base64url) |
| `GET /api/admin/users`, `GET /api/admin/packs` | session + admin | users with device count and enabled packs; packs from the schema plan's `pack_counts()` (no own count queries) <!-- Updated: Red Team 2026-12-02 - shared pack_counts --> |

Credential resolution: the route says which kind it accepts. Publish token: constant-time compare as today;
on any non-publish route it is 403. Device: `hex(sha256(token))` → `rpc/device_user`; null → 401. Session:
`clerk::verify` → `rpc/web_user(sub, email)`; `is_admin = row.is_owner && email_verified == true && email`
equals `ADMIN_EMAIL` ignoring ASCII case. The owner row is bound only by the operator (`owner_bind`, phase 7).
<!-- Updated: Red Team 2026-12-02 - admin requires bound owner and verified email --> Unknown paths still answer 401 to a caller with no valid credential.

## Tasks & Steps

1. [ ] Replace `Role` with `Credential { Publish, Device, Session, None }` on routes and a resolved `Caller`
   (`Owner`, `Device(user_id)`, `Web(WebUser)`); keep "empty secret never matches".
   <!-- Updated: Red Team 2026-12-02 - stop reading CLIENT_TOKEN -->
   Remove the `env.secret("CLIENT_TOKEN")?` read (`lib.rs:40-44`); only `PUBLISH_TOKEN` is read, so phase 7 can
   delete the `CLIENT_TOKEN` secret safely.
2. [ ] Scope `items.rs` and `events.rs`: every PostgREST filter adds `user_id=eq.<uuid>`; insert carries
   `user_id`; `on_conflict=user_id,dedupe_key`.
3. [ ] Implement `me.rs`, `web.rs`, `link.rs` per the table. Device tokens and link codes: 32 bytes from
   `crypto.getRandomValues`, base64url without padding; only SHA-256 hex leaves the Worker. Generation takes
   an injected `fill(&mut [u8])` so native tests can supply bytes. <!-- Updated: Red Team 2026-12-02 - injected generator -->
4. [ ] `require_admin` returns `error(403, "forbidden")`; used by both admin routes.
5. [ ] `vocab.rs`: log `vocab.tick status=<s> sent=<n> exhausted_today=<n> not_due=<n>` (numbers only).
6. [ ] `wrangler.toml` assets block; asset paths never shadow API paths (no `.html` under `/api`, `/items`,
   `/events`, `/me`, `/link/redeem`).
7. [ ] Tests (native): route table incl. 404/405 for new paths; credential per route; publish token on a
   device route → 403; `require_admin` cases (verified match, unverified, other email, case-insensitive);
   challenge validation; token encoding length; query strings carry `user_id` (string-building helpers are
   unit-testable); log line format; token generator with an injected fill gives the expected base64url and
   hash; admin requires `is_owner` (a verified admin email on a non-owner row is not admin); config loading
   succeeds with `CLIENT_TOKEN` absent. <!-- Updated: Red Team 2026-12-02 - tests for findings 8, 10, 12 -->

## Verification

- `cargo test --workspace`; `cd crates/worker && worker-build --release`; bundle size recorded vs phase 1.
- Wasm build gate: `cargo build -p os-widget-worker --target wasm32-unknown-unknown --release` must pass
  before the phase is done (catches a randomness or web-sys feature missing only on wasm).
  <!-- Updated: Red Team 2026-12-02 - wasm build gate -->
- `wrangler dev` with no `CLIENT_TOKEN` in `.dev.vars`: every route answers as specified.
- `npx wrangler dev` against the local Supabase stack: curl a device token created via SQL, a publish token,
  and a session token from the dev instance (`web/spike.html` served locally), each hitting the table above.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| A query misses the user filter | phase 8 isolation check, or a local curl as user B sees A's item | Every PostgREST path is built by one helper that requires `user_id`; tests assert it. |
| Extra RPC per device request raises latency | slower sync | Wait time is not CPU; acceptable. If needed later, fold `device_user` into one RPC per endpoint. |
| Assets block breaks `worker-build` output | deploy error | Research marks it [UNVERIFIED]; phase 1 spike deploy already exercises `[assets]` with the Rust build. |
| `/link/redeem` abuse | many 400s in logs | 256-bit codes make guessing infeasible; Cloudflare free-plan request limits apply; no extra limiter planned. |

## Rollback

Redeploy the previous Worker commit and run the phase 2 down script(s) (the new code needs the new schema).
Dump restore is last resort only (phase 7). <!-- Updated: Red Team 2026-12-02 - rollback via down scripts -->
