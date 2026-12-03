---
phase: 8
title: "Web admin pages and end-to-end check"
status: pending
priority: P1
effort: "9h"
dependencies: [7]
---

# Phase 8: Web admin pages and end-to-end check

## Goal

The admin runs the pipeline from web pages (criterion 6 on the web, counters and the provider switch for 7a, licences for 9, CSV export download), reached through one proxy prefix in the main Worker behind its Clerk admin check; `POST /vocab/words` and `vocab_upsert` are retired so the pipeline is the only writer into packs; and the full AC8 UI matrix passes with real Vietnamese translations. **Starts only after the multi-user web app plan (`261202-1503-multi-user-web-app`) is done.**

## Context

- Extension points named by the web-app plan (`plans/261202-1503-multi-user-web-app/plan.md` "Extension points for the pipeline plan"): `web::require_admin(&WebUser)` in `crates/worker/src/web.rs`; every `/api/admin/*` route goes through it; pages `web/admin-pipeline.html` + `web/assets/admin-pipeline.js`, reusing `web/assets/session.js` (`signedIn()`, `api(path, init)`) and the nav in `web/admin.html`. [UNVERIFIED until that plan is merged] re-grep these names before editing.
- Pipeline API: phases 3 and 6. The pages call exactly the same routes as the CLI; no pipeline logic changes.
- <!-- Updated: Red Team 2026-12-02 - retirement callers --> Callers of `POST /vocab/words` / `vocab_upsert` found on 2026-12-02 (re-grep before removing): `crates/worker/src/vocab.rs:112-125` (handler and RPC), `crates/worker/src/lib.rs:96` (route) and its tests `:149,174,196`; `supabase/tests/vocab_tick.test.sql:56` (seed helper) and `:265-347` (upsert and grant cases); `docs/architecture.md:149,210,244,247`; `docs/setup-guide.md:101`; the web-app plan's `phase-03-worker-auth-and-api.md:46` table; the CLI stopped calling it in phase 5 (`grep -rn "vocab/words" crates/cli` empty). Producers (blog workflow, Hermes) use `POST /items` only.

## Files

- Modify: `crates/worker/wrangler.toml` (`[[services]] binding = "PIPELINE", service = "os-widget-pipeline"`)
- <!-- Updated: Red Team 2026-12-02 - single proxy path --> Modify: `crates/worker/src/lib.rs` (`route`: `/api/admin/pipeline/*` → proxy, after `web::require_admin`) and create `crates/worker/src/pipeline_proxy.rs` (strip the `/api/admin/pipeline` prefix, set `Authorization: Bearer <PIPELINE_ADMIN_TOKEN>` replacing any client header, forward method, query and body stream through the binding, return the response stream unparsed)
- Create: `web/admin-pipeline.html` and `web/assets/admin-pipeline.js` (packs list, pack page, add words, CSV export download, providers), reusing `web/assets/session.js` and the nav in `web/admin.html`
- <!-- Updated: Red Team 2026-12-02 - retire vocab_upsert --> Retire the second writer: modify `crates/worker/src/vocab.rs` (remove the `POST /vocab/words` handler; keep the cron tick) and `crates/worker/src/lib.rs` (remove the route and its tests); create `supabase/migrations/20261205000003_retire_vocab_upsert.sql` (drops `vocab_upsert`) and `supabase/rollback/20261205000003_retire_vocab_upsert.down.sql` (recreates it from the schema plan's definition); modify `supabase/tests/vocab_tick.test.sql` (seed helper inserts into `pack_words` directly; upsert cases removed; grant case asserts the function is gone)
- Modify: `docs/architecture.md` (§4.1 remove the `POST /vocab/words` row; §4.4 and §4.5 the single writer and the web route), `docs/setup-guide.md` (token table; binding, secrets and the rotation procedure below)
- Create: `plans/261202-1505-enrichment-pipeline/reports/acceptance-web.md`

## Secrets decision

<!-- Updated: Red Team 2026-12-02 - secret rotation --> The main Worker holds the same `PIPELINE_ADMIN_TOKEN` as the pipeline Worker (simplest; the pipeline Worker must stay public for the CLI, so a binding-only identity would not remove the token). One rotation procedure covers both Workers and both shared secrets (`PIPELINE_ADMIN_TOKEN`, `SUPABASE_SERVICE_ROLE_KEY`): generate the new value; `npx wrangler secret put <NAME>` in `crates/pipeline-worker`, then at once in `crates/worker`; update the Keychain item; check `os-widget pack list` and the web packs page. Between the two `secret put` calls the web admin may return 401 for a few seconds; that is accepted.

## Tasks & Steps

1. [ ] Read the web app plan and its merged code; confirm the extension-point names above or record the actual ones here before editing.
2. [ ] **[operator]** `npx wrangler secret put PIPELINE_ADMIN_TOKEN` in `crates/worker` (same value as the pipeline Worker).
3. [ ] <!-- Updated: Red Team 2026-12-02 - router-level auth test --> Proxy route behind `web::require_admin`. Router-level tests: every path under `/api/admin/pipeline/` (a table of all pipeline routes plus an unknown one) returns 401 without a session and 403 for a non-admin session, before any binding call; the client's own `Authorization` header is replaced, never forwarded; prefix stripping maps each path correctly.
4. [ ] <!-- Updated: Red Team 2026-12-02 - web scope per owner --> Pages: **packs** (list, create); **pack** (counts from `pipeline_status`, which uses the schema plan's `pack_counts`; recent failures with reasons; jobs; sources and licences; publish/unpublish; choose source; start enrich; start translate per target language; "run next batch now"); **add words** (paste or upload `.txt`; book extraction stays in the CLI); **CSV export** (download only; import stays in the CLI, so there is no browser CSV parser); **providers** (counters, threshold, exhausted until, last error, enable/disable toggle).
5. [ ] Retire the second writer: re-grep callers (Context list); check the main Worker log has no `POST /vocab/words` request in the last 7 days; then remove the route and handler, write the drop migration and its down script, update `vocab_tick.test.sql`. Ask the web-app plan owner to drop the row from its phase-03 table (cross-plan note in the report).
6. [ ] **Push gate** as in phase 3 step 8 (dry-run lists only `20261205000003_retire_vocab_upsert.sql`); rehearse the down script locally; push.
7. [ ] Deploy the main Worker and the web app as that plan documents.
8. [ ] **C6 on the web:** create a draft pack, paste 10 words, enrich, translate to vi, watch counts change, run next batch; repeat runs make no duplicates.
9. [ ] **C7a/C9 on the web:** providers page shows counters and the toggle works; pack page lists sources and licences; CSV export downloads the same file as `pack export`.
10. [ ] <!-- Updated: Red Team 2026-12-02 - full AC8 matrix --> **C8 full UI matrix** with real translations from the English pack: for each of popup, widget (each size the app ships) and web card view, check (a) `translation_lang` Vietnamese → vi gloss, definitions and examples with the English word; (b) "Theo máy" with macOS preferred language Vietnamese → vi; (c) "Theo máy" with English → original only; (d) a pack word with no vi translation → original; (e) a Google-translated word shows "Dịch bởi Google"; (f) switching the setting changes the shown card without resending it. Screenshots per cell in the report.
11. [ ] A non-admin account calling `/api/admin/pipeline/packs` gets 403; a signed-out call gets 401.

## Verification

- `cargo test --workspace`; `supabase test db`; the web app's own test command; `reports/acceptance-web.md` with the AC8 matrix screenshots, the 401/403 checks and the retirement grep.

## Risk Assessment

| Risk | L x I | Signal | Response |
|---|---|---|---|
| Web app plan changes the admin check or router shape | M x M | step 1 finds different names | adapt the proxy to that plan's helpers; no pipeline change |
| Proxy parses large bodies and exceeds CPU | M x M | `exceededCpu` on export | forward streams only; never call `.json()`/`.text()` on proxied bodies |
| Admin token forwarded from the browser | L x H | test in step 3 fails | the proxy always overwrites `Authorization` |
| An unknown producer still calls `POST /vocab/words` | L x M | requests in the 7-day log check | keep the route, ask the owner, migrate that producer to the pipeline first |
| Main Worker regression | L x H | existing routes' tests fail | full `cargo test --workspace` and the existing acceptance scripts before deploy |

## Rollback

Remove the `/api/admin/pipeline/*` route and the binding, redeploy the previous main Worker build; the CLI keeps working against the pipeline Worker. The retirement is undone by the down script (recreates `vocab_upsert`) plus the previous main Worker build. Pages are removed with the web app's normal deploy. No dump restore.
