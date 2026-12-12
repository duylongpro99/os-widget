---
phase: 6
title: "Live acceptance and docs"
status: completed
priority: P1
effort: "6h"
dependencies: [4, 5]
---

# Phase 6: Live acceptance and docs

## Goal

Ship the migration, Worker and app, prove C1 to C5 and C7 on the live project, document the import, and document that import is the only writer of pack items now that `os-widget ingest` and `POST /vocab/words` are gone.

## Who does the live work (owner, 2026-12-12)

This phase's session does every live step itself: it installs the app, takes the backup, checks `supabase migration list --linked`, pushes the migration and deploys the Worker, using the logins already on this machine and the publish token from `OS_WIDGET_PUBLISH_TOKEN` as the CLI reads it today. The token is never printed, echoed or written to a report. If the backup fails or the migration list shows anything other than `20261213000000` as the only local-only version (any remote-only version, or another pending one), stop before the push and report to the supervisor, who asks the owner. At the end the session unpublishes and deletes the test pack `import-test`.

## Files

- Create: `plans/261202-1505-enrichment-pipeline/reports/acceptance.md`
- Modify: `docs/architecture.md`:
  - §3.2 vocab rules (`:122`, `:124`): `check_vocab` is shared by `POST /items` and `pack_import`'s rules; drop `POST /vocab/words` and `ingest`; add the `kind` rule.
  - §4.1 endpoint table (`:160` row `POST /vocab/words` removed; pack routes added) and the token paragraph (`:162`: the publish token calls `POST /items` and the pack routes).
  - §4.4 diagram (`:217-226`: `CLI ingest` and `API từ điển` replaced by `os-widget pack import` → `POST /packs/{slug}/import` → `pack_import`), the data-contract table (`:280`: writer of `pack_words` is `pack_import`), the trigger paragraph (`:286`), and the ingest bullets (`:303-306` removed; one bullet says import is the only writer and links `docs/pack-import-format.md`).
  - §8 CPU row (`:441`): keep the measured numbers but mark the `POST /vocab/words` figure as a removed route; add the measured import CPU from phase 3.
- Modify: `docs/setup-guide.md`: token table `:101` (publish token: `POST /items`, pack routes); §4 vocab bullet `:199` (fill packs with `os-widget pack import`, link the new section); new section "Nhập gói từ file" (create pack, template, dry run, import, re-import, error format).
- Link `docs/pack-import-format.md` from both.

## Tasks & Steps

1. [x] Install the phase 5 app build first (old builds drop cards without `ipa`).
2. [x] Backup (`docs/setup-guide.md` §6) to a path outside the repo; record file names only.
3. [x] `supabase migration list --linked`: only `20261213000000` is local-only. Otherwise stop and report (see above).
4. [x] `supabase db push`; then deploy the Worker right away (the old Worker's `POST /vocab/words` fails between the two; nothing calls it).
5. [x] **C1:** `pack create import-test --name "Import test" --source en --target vi`; `pack status` shows `en → vi`; a `target_lang: "ja"` file is rejected with nothing written.
6. [x] **C2:** `pack template` both formats; both import cleanly in dry run.
7. [x] **C3:** import a 20-item Excel file (words, phrases, idioms, collocations); re-import → all unchanged; edit one gloss → 1 updated.
8. [x] **C4:** a file with three broken rows → three errors with rows and columns, SQL count of the pack unchanged.
9. [x] Extension check: `pack targets import-test vi,ja`; import a two-item `ja` file; `pack status` shows both languages.
10. [x] **C5:** publish `import-test`, let the sender pick an idiom; screenshot popup, widget and detail with Vietnamese.
11. [x] **C7:** `curl -s -o /dev/null -w '%{http_code}' -X POST -H "Authorization: Bearer $OS_WIDGET_PUBLISH_TOKEN" "$OS_WIDGET_SERVER/vocab/words"` prints `404` (header built from the env, token not echoed); `os-widget ingest words x.txt` exits non-zero with "unrecognized subcommand"; `select to_regprocedure('public.vocab_upsert(text, jsonb)')` returns null on the linked database; the scheduled send still works (one `vocab.tick` line in `wrangler tail` within 5 minutes, or the next item of the `english` pack arrives).
12. [x] Docs as listed above; `git grep -nE 'vocab/words|os-widget ingest|vocab_upsert' -- docs/architecture.md docs/setup-guide.md` finds only the §8 historical note.
13. [x] Clean up: `pack unpublish import-test`, then `delete from public.language_packs where slug = 'import-test';` through `psql "$SUPABASE_DB_URL"` (`pack_words` and `pack_word_translations` cascade); `pack list` no longer shows it. Items already sent from it stay in `items` until their TTL.

## Verification

- `reports/acceptance.md` with commands, outputs and screenshots per criterion (C1 to C5, C7), the backup file names, the migration list before the push and the clean-up result. No token or connection string appears in it.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| Backup or migration list looks wrong | dump fails, or an unexpected version is listed | stop before the push; report to the supervisor |
| Sender picks a test item for the owner's Mac | an `import-test` card appears | expected during C5; the pack is unpublished and deleted in step 13 |
| Docs elsewhere still name `ingest` | grep in step 12 | `docs/roadmap.md` keeps its history lines; only current-behaviour docs change |
