---
phase: 3
title: "Worker pack routes"
status: pending
priority: P1
effort: "5h"
dependencies: [2]
---

# Phase 3: Worker pack routes

## Goal

The main Worker exposes pack management and import to the publish token, forwarding import files to SQL without parsing them.

## Context

- Router: `crates/worker/src/lib.rs` `route()` (~line 89), roles in `auth.rs` (`Role::Publish` today allows `POST /items` and `POST /vocab/words`).
- PostgREST helper: `crates/worker/src/supabase.rs` (`rpc`).
- CPU: 10 ms per invocation (`docs/architecture.md` §8).

## Files

- Create: `crates/worker/src/packs.rs`
- Modify: `crates/worker/src/lib.rs` (routes), `crates/worker/src/auth.rs` tests if the role table lives there
- Modify: `docs/architecture.md` §4.1 endpoint table

## Routes (publish role; client token → 403)

| Route | Calls |
|---|---|
| `GET /packs` | `pack_list` |
| `POST /packs` | `pack_create` |
| `GET /packs/{slug}` | `pack_info` |
| `PATCH /packs/{slug}` | `pack_update` |
| `POST /packs/{slug}/import?dry_run=true\|false` | `pack_import` |

Import: reject `Content-Length` over 5 MB (413) before reading; build the RPC body by string concatenation `{"p_slug":<json string>,"p_dry_run":<bool>,"p_file":` + raw body + `}`, never `serde_json` on the file; PostgREST 400 for invalid JSON → 400 `{"error":"invalid json"}`; a result with `errors` → 422 with that body; else 200.

## Tasks & Steps

1. [ ] Routes and handlers; unknown slug → 404.
2. [ ] Unit tests: role checks (client 403, none 401), slug validation, body assembly with a body containing `}` and unicode, 413.
3. [ ] Local run against `supabase start` with a fixture file; measure CPU of a 2,000-item import with `wrangler dev` and record it.
4. [ ] `cargo test --workspace`.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| Conflicts with the web-app plan editing `lib.rs` | merge conflict | keep route lines grouped; whichever merges second rebases |
| Publish token now reads pack metadata | — | only counts and names, no item content; documented in §4.1 |
