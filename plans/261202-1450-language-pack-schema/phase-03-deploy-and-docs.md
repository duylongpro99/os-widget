---
phase: 3
title: "Deploy, live check and docs"
status: in-progress
priority: P1
effort: "2h"
dependencies: [1, 2]
---

# Phase 3: Deploy, live check and docs

## Goal

The migration and the new Worker build run on the live project with a backup taken first, vocab sending is
proven unchanged, and the docs describe the pack tables and the data contract.

## Context

- Deploy pattern from the vocab milestone (`plans/261124-1415-m4-vocab/phase-07-deploy-va-nghiem-thu-server.md`):
  `supabase link --project-ref <ref>`, `supabase migration list --linked`, `supabase db push --dry-run`,
  `supabase db push`, then `npx wrangler deploy` in `crates/worker`.
- Live checks: `scripts/acceptance-vocab.sh` (needs `PUBLISH_TOKEN`, `CLIENT_TOKEN`, `SUPABASE_DB_URL` in the
  environment; never print them).

## Files

- Modify: `docs/architecture.md` (section 4.4: pack tables, `pack_word_body`, the contract table from
  `plan.md`; replace the `vocab_words` description)
- Modify: `docs/setup-guide.md` (how to apply migrations and take a backup; the `SUPABASE_SERVICE_ROLE_KEY`
  Worker secret, which is undocumented today)
- Modify: `scripts/acceptance-vocab.sh` where it queries `vocab_words` directly, and make it delete the words it
  ingests (`acceptance-*` origins) when it ends, so test words never stay in the published pack
- Modify: `scripts/usage-report.sh:154-161` (counts `vocab_words`; count `pack_words` and
  `pack_word_translations` instead) <!-- Updated: Red Team 2026-12-02 - all vocab_words consumers -->
- Create: `plans/261202-1450-language-pack-schema/reports/acceptance.md`

## Tasks & Steps

1. [ ] **[operator]** Backup: `supabase db dump --linked -f <outside the repo>/before-language-packs.sql` and
   a data-only dump of `vocab_words`. Record the file names (not contents) in the report.
2. [ ] Record `select count(*) from vocab_words` and the number of rows with a non-blank `context`.
3. [ ] Gate: `supabase migration list --linked` shows no remote-only versions (this plan runs first, so none are
   expected). `supabase db push --dry-run` lists only `20261203000000_language_packs.sql`; then `supabase db push`.
4. [ ] Check: pack `english` is published with `target_langs {vi}`; `pack_words` count and `context` count equal
   step 2; `vocab_words` no longer exists; `anon` cannot read the pack tables.
5. [ ] Deploy the Worker; run `scripts/acceptance-vocab.sh` (all criteria) after adapting its direct
   `vocab_words` queries.
6. [ ] Wait for the next due tick (or temporarily lower `vocab_interval_minutes` and restore it): the log shows
   `vocab.tick status=sent` and the card renders in the installed app exactly as before.
6a. [ ] Run `scripts/usage-report.sh` and confirm the database figures are present (no `na`).
7. [x] Update the two docs files (this plan owns the setup-guide section "migrations and backup": dump, gate on
   remote-only versions, dry-run, push, per-migration down scripts; the other two plans link to it); verify every claim against the migration file.

## Verification

- Acceptance report with the counts before and after, the script output, the tick log line and the restored
  setting.

## Rollback

Run the rehearsed down script from phase 1 and redeploy the previous Worker commit. The full dump is the last
resort only; at this point no other plan has touched live, so it is still safe here. The Worker change is additive (an
optional field), so the old Worker also works against the old schema.
