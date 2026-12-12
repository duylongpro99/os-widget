---
title: "Pack import from Excel or JSON"
description: "The owner imports Excel or JSON files of pre-translated items (words, phrases, idioms, collocations) into a language pack whose source and target languages are explicit, through one validated input schema, from the CLI and later the web."
status: pending
priority: P1
effort: 48h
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

The owner creates a pack that names its source language and target languages, fills a template (`.xlsx` or `.json`) with words, phrases, idioms or collocations together with their translation, runs `os-widget pack import <file> --dry-run` to see every error with its row and column, then imports for real. Re-importing the same file changes nothing. The cards show in the installed app with the item kind instead of a missing IPA. Later the same import runs from a web admin page.

## Decisions (owner, 2026-12-12)

- **Direction is explicit.** A pack has `source_lang` and `target_langs`. Every file declares `source_lang` and one `target_lang` in its header; the import is rejected when `source_lang` differs from the pack's or `target_lang` is not one of the pack's targets. One file holds one direction; a second target is a second file.
- **The file carries the translations.** No enrichment source, no translation provider, no LLM, no quota. Translations are stored with `provider = null`.
- **Items have a `kind`:** `word`, `phrase`, `idiom` or `collocation`. `ipa` and `pos` are required only for `word`. The envelope, the macOS app and the web card change in this plan.
- **Import from the CLI first** (`os-widget pack import`); a web upload page comes last, after the web-app plan.
- Planner: **one validator.** SQL `pack_import` is the authoritative check (the CLI and the web only convert Excel to the JSON shape and show the errors SQL returns), so the rules are written once. The main Worker forwards the file to SQL without parsing it (10 ms CPU limit). The envelope's `check_vocab` gets the same `kind` rule so `POST /items` accepts the new cards; a shared fixture list keeps the two in step.
- Planner: **all or nothing.** One malformed item rejects the whole file; items absent from the file are left alone; an item whose source part changed resets that item's other languages to `pending` (existing trigger) and the report counts them.

## Phases

| # | Phase | Status | Depends on |
|---|-------|--------|------------|
| 1 | [Input schema and item kinds](./phase-01-input-schema-and-item-kinds.md) | Pending | none |
| 2 | [Import SQL migration](./phase-02-import-sql-migration.md) | Pending | 1 |
| 3 | [Worker pack routes](./phase-03-worker-pack-routes.md) | Pending | 2 |
| 4 | [CLI pack commands and Excel reader](./phase-04-cli-pack-commands.md) | Pending | 3 |
| 5 | [App rendering of item kinds](./phase-05-app-item-kinds.md) | Pending | 1 |
| 6 | [Live acceptance and docs](./phase-06-live-acceptance-and-docs.md) | Pending | 4, 5 |
| 7 | [Web import page](./phase-07-web-import-page.md) | Pending | 6 + web-app plan done |

Phase 5 owns `apps/macos/**` only and runs in parallel with phases 2 to 4.

## Cross-plan dependencies

- Schema plan (done): reuses `language_packs`, `pack_words`, `pack_word_translations`, `pack_counts`, `pack_word_body` and the two `pack_words` triggers unchanged.
- Web-app plan (`261202-1503-multi-user-web-app`, pending): its card view must accept the optional `ipa`/`pos` and show `kind` (phase 7 here does it if that plan merged first; otherwise its author takes the envelope rule from `docs/architecture.md`). Its "Dịch bởi Google" line becomes dead but harmless; its "Extension points for the pipeline plan" now host the import page.
- File ownership: `crates/envelope/src/vocab.rs`, `docs/schemas/pack-import.schema.json`, `crates/envelope/tests/fixtures/pack-import/**`, migration `20261213000000_pack_import.sql`, `supabase/rollback/20261213000000_pack_import.down.sql`, `supabase/tests/pack_import.test.sql`, `crates/worker/src/packs.rs` plus its route lines in `crates/worker/src/lib.rs`, `crates/cli/src/pack/**`, `apps/macos/**` vocab views, own sections in `docs/architecture.md` and `docs/setup-guide.md`, `docs/pack-import-format.md`.

## Extension trace

- **Second target (ja):** stable: file format, SQL, routes, CLI. Changes: `pack targets english vi,ja`, then import a `target_lang: "ja"` file. Proven in phase 6 by importing a two-item `ja` file into a test pack.
- **Second source language:** stable: everything; a pack with `source_lang: "ja"` takes files declaring `ja`. No code change.

## Non-goals

Any enrichment lookup or machine translation; LLM; quota; CSV review; exporting a pack back to a file; deleting items through import; changing `os-widget ingest` or `POST /vocab/words`; per-user sending (web-app plan); payments.

## Success Criteria

- [ ] C1: a pack shows its `source_lang → target_langs` in `pack status` and on the web page; a file whose direction does not match is rejected before any write.
- [ ] C2: `docs/schemas/pack-import.schema.json` and `docs/pack-import-format.md` define the format; `pack template` writes a valid `.xlsx` and `.json` with one word, one idiom and one collocation.
- [ ] C3: importing a valid file adds every item with its translation; re-importing it reports 0 added, 0 updated; an edited item is updated alone.
- [ ] C4: a file with one bad item writes nothing and names every bad item by row and column (Excel) or JSON path.
- [ ] C5: an idiom without IPA or POS shows in popup, widget and detail view with its kind label and Vietnamese translation.
- [ ] C6: the web page imports the same files with the same report (phase 7).
- [ ] `cargo test --workspace`, `supabase test db` and the app tests pass; no Worker invocation ends `exceededCpu`.

## Revision history

- 2026-12-02: first version (enrichment, three-provider translation rotation, CSV review, 8 phases, 84h) with red-team review. Superseded; see git history of this folder.
- 2026-12-12: owner replaced it with file import (this version).

## Unresolved questions

1. `os-widget ingest words|book` and `POST /vocab/words` still write into the `english` pack through Free Dictionary. Re-ingesting a word that was imported overwrites its entry and sends its translations back to `pending`. Keep them, or retire them here so import is the only writer?
2. Is an export command (pack → `.xlsx`/`.json` in the same format) wanted, so existing items can be edited and re-imported? It is a non-goal for now.
