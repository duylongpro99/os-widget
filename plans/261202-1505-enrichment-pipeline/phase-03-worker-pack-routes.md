---
phase: 3
title: "Worker pack routes"
status: completed
priority: P1
effort: "5.5h"
dependencies: [2]
---

# Phase 3: Worker pack routes

## Goal

The main Worker exposes pack management and import to the publish token, forwarding import files to SQL without parsing them. `POST /vocab/words` is removed, so import is the only writer of pack items (owner, 2026-12-12); the scheduled `vocab_tick` call stays.

## Context

- Router: `crates/worker/src/lib.rs` `route()` (~line 89); `Route::PostVocabWords` at `:68`, its handler call at `:57`, its role at `:79`, its match arm at `:96-99`, its tests at `:148-151`, `:160`, `:174`, `:196`.
- `crates/worker/src/vocab.rs`: the POST part is `:13-127` (`MAX_WORDS`, `MAX_ORIGIN_CHARS`, `Batch`, `Invalid`, `parse_batch`, `word_field`, `upsert_args`, `post`) and its tests `:170-270`; the tick part (`TickResult`, `tick_log_line`, `sanitize`, `tick`, tests `:272-295`) stays.
- PostgREST helper: `crates/worker/src/supabase.rs` (`rpc`).
- CPU: 10 ms per invocation (`docs/architecture.md` §8).

## Files

- Create: `crates/worker/src/packs.rs`
- Modify: `crates/worker/src/lib.rs` (pack routes in; `/vocab/words` route, variant, role and handler call out)
- Modify: `crates/worker/src/vocab.rs` (delete the POST part and its tests; module doc says it holds only the scheduled send)
- Modify: `crates/envelope/src/vocab.rs:57-58` and `crates/envelope/tests/vocab.rs:1` doc comments only (they name `POST /vocab/words` and the ingest command; after phase 1 merged)
- Docs (`docs/architecture.md` §4.1) are written in phase 6.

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

1. [x] Routes and handlers; unknown slug → 404.
2. [x] Unit tests: role checks (client 403, none 401), slug validation, body assembly with a body containing `}` and unicode, 413.
3. [x] Remove `POST /vocab/words`: delete the route arm, `Route::PostVocabWords`, its role and handler call; delete the POST part of `vocab.rs` and its tests; keep `vocab::tick` and its tests. Tests in `lib.rs`: `route(&Method::Post, "/vocab/words")` is `Err(404)` (replaces the old 405 loop and the `Ok(Route::PostVocabWords)` assertion); the publish-role test lists `PostItems` and the pack routes only. `cargo build -p worker` shows no dead code warning.
4. [x] Local run against `supabase start` with a fixture file; measure CPU of a 2,000-item import with `wrangler dev` and record it. Done: upper bound 9–10 ms per request locally (workerd process CPU over 20 dry runs of a 2,000-item, 1.47 MB file); the live figure is read from `cpuTime` in `wrangler tail` in the live acceptance phase.
5. [x] Against `wrangler dev --test-scheduled`: `POST /vocab/words` with the publish token answers 404; the scheduled handler still runs (`curl "http://localhost:8787/__scheduled?cron=*/5+*+*+*+*"` logs one `vocab.tick status=…` line).
6. [x] `cargo test --workspace`; `git grep -n 'vocab/words\|vocab_upsert' -- crates/worker crates/envelope` finds only the 404 test.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| Conflicts with the web-app plan editing `lib.rs` | merge conflict | keep route lines grouped; whichever merges second rebases |
| Web-app plan's phase 3 still lists `POST /vocab/words` | its route table | whichever merges second drops it; the route stays gone |
| Publish token now reads pack metadata | — | only counts and names, no item content; documented in §4.1 |
