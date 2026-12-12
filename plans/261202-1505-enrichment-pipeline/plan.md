---
title: "Pack import from Excel or JSON"
description: "The owner imports Excel or JSON files of pre-translated items (words, phrases, idioms, collocations) into a language pack whose source and target languages are explicit, through one validated input schema, from the CLI; import becomes the only writer of pack items."
status: completed
priority: P1
effort: 46h
branch: main
tags: [feature, backend, database, cli, macos]
blockedBy: []
blocks: []
created: 2026-12-02
---

# Pack import from Excel or JSON

## Overview

Plan 2b of 3 of the multi-user work. **Revised 2026-12-12 by owner decision:** the enrichment and machine-translation pipeline (Free Dictionary and WordNet enrichment, Azure/Google/DeepL rotation, quota, separate pipeline Worker, CSV review) is dropped. The owner now prepares the content and its translations, and imports them as one file per source→target direction. Data contract: [schema plan](../261202-1450-language-pack-schema/plan.md) (completed, migration `20261203000000_language_packs.sql` live). Format contract: [input schema](./phase-01-input-schema-and-item-kinds.md#input-schema).

## Outcome

The owner creates a pack that names its source language and target languages, fills a template (`.xlsx` or `.json`) with words, phrases, idioms or collocations together with their translation, runs `os-widget pack import <file> --dry-run` to see every error with its row and column, then imports for real. Re-importing the same file changes nothing. The cards show in the installed app with the item kind instead of a missing IPA. Import is the only way items enter a pack: `os-widget ingest` and `POST /vocab/words` are gone. A web admin page for the same import is a follow-up recorded in the web-app plan.

## Decisions (owner, 2026-12-12)

- **Direction is explicit.** A pack has `source_lang` and `target_langs`. Every file declares `source_lang` and one `target_lang` in its header; the import is rejected when `source_lang` differs from the pack's or `target_lang` is not one of the pack's targets. One file holds one direction; a second target is a second file.
- **The file carries the translations.** No enrichment source, no translation provider, no LLM, no quota. Translations are stored with `provider = null`.
- **Items have a `kind`:** `word`, `phrase`, `idiom` or `collocation`. `ipa` and `pos` are required only for `word`. The envelope, the macOS app and the web card change in this plan.
- **Import from the CLI** (`os-widget pack import`). The web upload page is a follow-up of the web-app plan (see below).
- Planner: **one validator.** SQL `pack_import` is the authoritative check (the CLI and the web only convert Excel to the JSON shape and show the errors SQL returns), so the rules are written once. The main Worker forwards the file to SQL without parsing it (10 ms CPU limit). The envelope's `check_vocab` gets the same `kind` rule so `POST /items` accepts the new cards; a shared fixture list keeps the two in step.
- Planner: **all or nothing.** One malformed item rejects the whole file; items absent from the file are left alone; an item whose source part changed resets that item's other languages to `pending` (existing trigger) and the report counts them.

## Decisions (owner, 2026-12-12, after the first planning pass)

- **Import is the only writer of pack items.** `os-widget ingest words|book`, `POST /vocab/words` and the SQL function `vocab_upsert` (used only by that route) are removed in this plan, with their tests and docs: phase 2 drops the function, phase 3 the route, phase 4 the CLI commands, phase 6 the docs. `vocab_tick`, its Cron Trigger and `pack_word_body` stay. Estimated cost: about 4 hours across phases 2, 3, 4 and 6.
- **No export command in this plan.** Exporting a pack back to `.xlsx`/`.json` is a follow-up (see "Follow-ups").
- **The web import page leaves this plan.** It is recorded as a follow-up of the web-app plan: [followup-pack-import-web-page.md](../261202-1503-multi-user-web-app/followup-pack-import-web-page.md). This plan ends with phase 6.
- **Phase 6 does the live work itself.** The phase 6 session installs the app, takes the backup, checks `supabase migration list --linked`, pushes the migration and deploys the Worker with the logins already on this machine and the publish token as the CLI reads it today (never printed). At the end it unpublishes and deletes the test pack `import-test`. The supervisor asks the owner again before the push only if the backup or the migration list looks wrong.

## Phases

| # | Phase | Status | Depends on |
|---|-------|--------|------------|
| 1 | [Input schema and item kinds](./phase-01-input-schema-and-item-kinds.md) | Completed | none |
| 2 | [Import SQL migration](./phase-02-import-sql-migration.md) | Completed | 1 |
| 3 | [Worker pack routes](./phase-03-worker-pack-routes.md) | Completed | 2 |
| 4 | [CLI pack commands and Excel reader](./phase-04-cli-pack-commands.md) | Completed | 3 |
| 5 | [App rendering of item kinds](./phase-05-app-item-kinds.md) | Completed | 1 |
| 6 | [Live acceptance and docs](./phase-06-live-acceptance-and-docs.md) | Completed | 4, 5 |

Phase 5 owns `apps/macos/**` only and runs in parallel with phases 2 to 4.

## Cross-plan dependencies

- Schema plan (done): reuses `language_packs`, `pack_words`, `pack_word_translations`, `pack_counts`, `pack_word_body` and the two `pack_words` triggers unchanged.
- Web-app plan (`261202-1503-multi-user-web-app`, pending): its card view must accept the optional `ipa`/`pos` and show `kind` (its author takes the envelope rule from `docs/architecture.md`). Its "Dịch bởi Google" line becomes dead but harmless. The web import page is its follow-up ([followup-pack-import-web-page.md](../261202-1503-multi-user-web-app/followup-pack-import-web-page.md)), linked from its "Extension points for the pipeline plan".
- Shared with the web-app plan, whichever merges second rebases: its phase 3 route table still lists `POST /vocab/words` (drop that row on rebase; the route no longer exists); its phase 2 edits `supabase/tests/vocab_tick.test.sql`, whose `add_words` helper phase 2 here rewrites to insert directly; its phase 7 edits `scripts/acceptance-vocab.sh`, whose ingest criteria 2 and 3 phase 4 here removes.
- File ownership: `crates/envelope/src/vocab.rs`, `docs/schemas/pack-import.schema.json`, `crates/envelope/tests/fixtures/pack-import/**`, migration `20261213000000_pack_import.sql`, `supabase/rollback/20261213000000_pack_import.down.sql`, `supabase/tests/pack_import.test.sql`, `crates/worker/src/packs.rs` plus its route lines in `crates/worker/src/lib.rs`, the `POST /vocab/words` part of `crates/worker/src/vocab.rs` (removed; the tick stays), `crates/cli/src/pack/**`, `crates/cli/src/ingest/**` and `crates/cli/tests/fixtures/{book,dictionary}/**` (deleted), the `ingest` lines of `crates/cli/src/main.rs`, criteria 2 and 3 of `scripts/acceptance-vocab.sh`, the `vocab_upsert` cases of `supabase/tests/language_packs.test.sql` and `supabase/tests/vocab_tick.test.sql`, `apps/macos/**` vocab views, own sections in `docs/architecture.md` and `docs/setup-guide.md`, `docs/pack-import-format.md`.

## Extension trace

- **Second target (ja):** stable: file format, SQL, routes, CLI. Changes: `pack targets english vi,ja`, then import a `target_lang: "ja"` file. Proven in phase 6 by importing a two-item `ja` file into a test pack.
- **Second source language:** stable: everything; a pack with `source_lang: "ja"` takes files declaring `ja`. No code change.

## Non-goals

Any enrichment lookup or machine translation; LLM; quota; CSV review; exporting a pack back to a file (follow-up); the web import page (follow-up of the web-app plan); deleting items through import; per-user sending (web-app plan); payments.

## Success Criteria

- [x] C1: a pack shows its `source_lang → target_langs` in `pack status`; a file whose direction does not match is rejected before any write.
- [x] C2: `docs/schemas/pack-import.schema.json` and `docs/pack-import-format.md` define the format; `pack template` writes a valid `.xlsx` and `.json` with one word, one idiom and one collocation.
- [x] C3: importing a valid file adds every item with its translation; re-importing it reports 0 added, 0 updated; an edited item is updated alone.
- [x] C4: a file with one bad item writes nothing and names every bad item by row and column (Excel) or JSON path.
- [x] C5: an idiom without IPA or POS shows in popup, widget and detail view with its kind label and Vietnamese translation.
- [x] C7: `os-widget ingest` is rejected by the CLI as an unknown command, `POST /vocab/words` answers 404, `vocab_upsert` no longer exists in the live database, and `docs/architecture.md` and `docs/setup-guide.md` name import as the only writer of pack items.
- [x] `cargo test --workspace`, `supabase test db` and the app tests pass; no Worker invocation ends `exceededCpu`. (Tests as of phases 1–5 on `main`; CPU from the live tail in [the acceptance report](./reports/acceptance.md).)

## Revision history

- 2026-12-02: first version (enrichment, three-provider translation rotation, CSV review, 8 phases, 84h) with red-team review. Superseded; see git history of this folder.
- 2026-12-12: owner replaced it with file import.
- 2026-12-12: owner answered the open questions: retire `os-widget ingest` and `POST /vocab/words` (phases 2, 3, 4, 6); no export (follow-up); web import page moved to the web-app plan as a follow-up (phase 7 and criterion C6 removed); phase 6 does the live push and deploy itself. Effort 48h → 46h.

## Follow-ups

- **Export:** `os-widget pack export <slug> --target <lang> <path.xlsx|path.json>` writing the import format, so existing items can be edited and re-imported. Not in this plan (owner, 2026-12-12).
- **Web import page:** recorded in the web-app plan, [followup-pack-import-web-page.md](../261202-1503-multi-user-web-app/followup-pack-import-web-page.md).

## Unresolved questions

None. Both earlier questions are answered in "Decisions (owner, 2026-12-12, after the first planning pass)".
