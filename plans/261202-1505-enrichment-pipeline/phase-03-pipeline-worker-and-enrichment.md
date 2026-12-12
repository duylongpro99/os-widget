---
phase: 3
title: "Pipeline Worker and Free Dictionary enrichment"
status: pending
priority: P1
effort: "13h"
dependencies: [2]
---

# Phase 3: Pipeline Worker and Free Dictionary enrichment

## Goal

A deployed Worker `os-widget-pipeline` with its own Cron Trigger and admin API, which enriches `pending` words of `freedict` packs in small idempotent batches; the Free Dictionary mapping and audio rule are shared with the CLI instead of copied.

## Context

- Free Dictionary mapping today: `crates/cli/src/ingest/dictionary.rs` — `SkipReason` `:29-61`, pure `map_entry` `:63` with helpers to `:198`, `MAX_MEANINGS`/`MAX_RELATED` `:24-25`; <!-- Updated: Red Team 2026-12-02 - audio rule to enrich --> the audio acceptance rule inside `check_audio` `:276-301` (200/206 with an `audio/` content type) and `audio_refused` `:218`. The HTTP `Dictionary` with sync pacing and retries `:226-310` stays in the CLI until phase 5 removes the CLI's own lookups. Callers: `crates/cli/src/ingest/mod.rs:21,147`, `crates/cli/src/main.rs:97,131`.
- PostgREST helper to duplicate (~70 lines): `crates/worker/src/supabase.rs:15-74` (`rows`, `rpc`, `send`, `UPSTREAM_FAILURE`); every `rpc` call is one subrequest (`:30-40` → `send` → `Fetch`). <!-- Updated: Red Team 2026-12-02 - duplication reason --> Duplicated because `crates/worker` is owned by the web-app plan running in parallel; a shared crate can follow once both plans have merged. Constant-time compare to duplicate: `crates/worker/src/auth.rs:37-43`.
- Worker template: `crates/worker/Cargo.toml` (`cdylib`, `worker = "0.9"`), `crates/worker/wrangler.toml` (`worker-build --release`, observability, `SUPABASE_URL` var).
- Limits (architecture §8): 10 ms CPU per invocation, 50 subrequests per invocation, fetch wait not counted. <!-- Updated: Red Team 2026-12-02 - CPU baseline --> Baseline: the existing one-RPC cron already runs p50 9 ms and 16-21 ms on a cold isolate without being stopped (`docs/architecture.md:382`); a new 5-minute cron Worker will be mostly cold.

## Files

- Create: `crates/enrich/Cargo.toml`, `crates/enrich/src/lib.rs`, `crates/enrich/src/freedict.rs` (moved `SkipReason`, `map_entry` and helpers, their fixture tests), `crates/enrich/src/audio.rs` (moved audio acceptance rule: `audio_acceptable(status, content_type)` and the refusal text)
- Modify: `crates/cli/src/ingest/dictionary.rs` (keep `Dictionary`, HTTP and pacing; use `enrich::freedict` and `enrich::audio`), `crates/cli/src/ingest/mod.rs` (imports only), `crates/cli/Cargo.toml` (depend on `enrich`)
- Modify: `Cargo.toml` (members: add `crates/enrich`, `crates/pipeline-worker`)
- Create: `crates/pipeline-worker/Cargo.toml`, `wrangler.toml`, `src/lib.rs` (router, auth, cron), `src/supabase.rs` (duplicated helper), `src/api.rs` (handlers), `src/batch.rs` (claim → step → apply; subrequest budget), `src/enrich.rs` (Free Dictionary fetch + audio probe)

## API (Bearer `PIPELINE_ADMIN_TOKEN`, 401 otherwise; JSON errors like the main Worker)

| Route | Calls |
|---|---|
| `GET /packs`, `POST /packs` | list; `pipeline_pack_create` |
| `GET /packs/{slug}` , `PATCH /packs/{slug}` | `pipeline_status`; `pipeline_pack_update` (publish/unpublish, source, targets) |
| `POST /packs/{slug}/words` | `pipeline_add_words` (max 1,000 per request) |
| `GET /packs/{slug}/words?status=&after=&limit=` | `pipeline_words` (response streamed through, not parsed) |
| `POST /packs/{slug}/entries` | `check_vocab` on each entry, then `pipeline_put_entries` (max 50 per request; one invalid entry rejects the request with its index and field) |
| `POST /packs/{slug}/jobs` | `pipeline_job_start` (`{step, lang?}`) |
| `POST /run` | one batch now, same code as cron; returns what it did (`{job, step, done, failed, retry, idle}`) |
| `GET /providers`, `PATCH /providers/{name}` | `pipeline_providers`; `pipeline_provider_set` |

Routes for CSV are added in phase 6; the translate step in `batch.rs` is added in phase 4 (until then `pipeline_claim` is called with `steps = {enrich}` and translate jobs stay `queued`).

## Tasks & Steps

1. [ ] Create `crates/enrich` (deps: `envelope`, `serde_json`) and move the pure Free Dictionary code and the audio acceptance rule with their tests unchanged; the CLI re-uses them. `cargo test --workspace` shows the same CLI test count plus the moved tests.
2. [ ] Scaffold `crates/pipeline-worker` from the main Worker's manifest pattern; `wrangler.toml`: `name = "os-widget-pipeline"`, cron `*/5 * * * *`, observability on, vars `SUPABASE_URL`, `PIPELINE_ENRICH_BATCH = "10"`, `PIPELINE_LEASE_SECONDS = "120"`.
3. [ ] Duplicate the PostgREST helper and constant-time compare with a doc line naming the source file and the ownership reason; empty admin secret matches nothing.
4. [ ] `batch.rs`: `pipeline_claim(steps, limit, lease, min_chars)` → for `enrich`: per word, GET `https://api.dictionaryapi.dev/api/v2/entries/en/<word>` with `worker::Delay` of 300 ms between requests (wall time, not CPU), map with `enrich::freedict::map_entry`, probe `audio_url` once and keep it only when `enrich::audio::audio_acceptable`. 404/no IPA/no definition/invalid → `failed` with the `SkipReason` text; 429/5xx/network → `retry` (no in-run retries). Then `pipeline_enrich_apply`. Log one line `pipeline.batch step=enrich pack=<slug> done=<n> failed=<n> retry=<n>` (no word text).
5. [ ] <!-- Updated: Red Team 2026-12-02 - subrequest cap --> Subrequest budget: `fn subrequests(step, provider, n)` counts every fetch incl. each RPC; enrich = 1 claim + n lookups + n audio probes + 1 apply. The batch size is `min(var, max n with subrequests ≤ 45)` (5 kept as margin); unit test for the enrich bound (n ≤ 21).
6. [ ] `scheduled`: one batch; never raises (logs and returns like `crates/worker/src/lib.rs:31-35`).
7. [ ] Unit tests (native, no network): routing and auth (401 for missing, wrong, empty secret), request validation (sizes, slug, step/lang), result classification of Free Dictionary statuses, entries validation via `check_vocab` with field path.
8. [ ] <!-- Updated: Red Team 2026-12-02 - migration order gate --> **Push gate:** merge `main` into the worktree; `supabase migration list --linked` shows no remote-only versions (every live migration exists locally). If the web app's `20261204*` migrations are live, rehearse that exact order locally (`supabase db reset` applies all, `supabase test db` passes). `supabase db push --dry-run` must list only `20261205000001_pipeline.sql`; if it lists another plan's not-yet-live migration, stop and coordinate — never push it.
9. [ ] **[operator]** Before pushing: a dump `supabase db dump --linked -f <outside the repo>/before-pipeline.sql` kept for the last resort only; record the file name. Then `supabase db push`.
10. [ ] **[operator]** In `crates/pipeline-worker`: `npx wrangler secret put SUPABASE_SERVICE_ROLE_KEY` and `PIPELINE_ADMIN_TOKEN` (`openssl rand -hex 32`, Keychain service `os-widget-pipeline-token`); `npx wrangler deploy`.
11. [ ] Live smoke with `curl` (token read from Keychain inside the command): create pack `pipeline-smoke` (draft, freedict), add 5 words incl. one nonsense word, start enrich, `POST /run` twice; status shows 4 done and 1 failed "not found"; `POST /run` again does nothing new. Delete the smoke pack with SQL afterwards.
12. [ ] <!-- Updated: Red Team 2026-12-02 - CPU gate on enforced signal --> CPU: `npx wrangler tail os-widget-pipeline --format json` over 10 cron batches and 10 `POST /run` batches. **Gate:** every invocation ends `outcome: ok` with no `exceededCpu`. Report CPU ms (p50, max, cold vs warm) in `reports/phase-03.md` without gating on it.

## Verification

- `cargo test --workspace`; `cargo build -p os-widget-pipeline --target wasm32-unknown-unknown --release` (or `worker-build --release` in the crate).
- Live smoke results, push-gate output and CPU table in `reports/phase-03.md`; `git diff --stat crates/worker` empty.

## Risk Assessment

| Risk | L x I | Signal | Response |
|---|---|---|---|
| Cloudflare stops batches for CPU | M x H | `exceededCpu` or `outcome` ≠ ok in tail | halve `PIPELINE_ENRICH_BATCH` (var); if cron runs still fail while warm `POST /run` passes, switch to the designed fallback: disable the pipeline cron and drive batches with `os-widget pack run --until-idle` (phase 5), which keeps one isolate warm; at 2 words still failing → stop and ask |
| Free Dictionary rate-limits the Worker IP | M x M | many `retry` results, 429 in logs | words stay pending and retry next run; lower batch size |
| Moving `map_entry` or the audio rule changes behaviour | L x M | a moved test fails | move code and tests verbatim; no edits in the same commit |
| Cron overlaps `POST /run` | M x L | two batches log the same job | `skip locked` lease in `pipeline_claim`; second caller gets "idle" |
| Pushing another plan's migration | L x H | dry-run lists a non-pipeline file | push gate step 8 stops |
| Admin token leak | L x H | unknown calls in tail | rotate with `wrangler secret put` (procedure in phase 8 covers both Workers once the proxy exists) |

## Rollback

<!-- Updated: Red Team 2026-12-02 - scoped rollback --> `npx wrangler delete os-widget-pipeline` (or deploy with no cron) stops all pipeline activity; the main Worker and sender are unaffected. The `crates/enrich` move is reverted by `git revert`. Database: run the phase 2 down script (only this plan's objects). A full dump restore is the last resort only: it would erase the web-app plan's users and devices and reset `translation_quota` (overspend risk); if ever used, first snapshot `translation_quota`, and after the restore set each provider's `chars_used` to the max of the snapshot and the restored value.
