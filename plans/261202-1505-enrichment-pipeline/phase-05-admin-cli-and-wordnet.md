---
phase: 5
title: "Admin CLI and WordNet enrichment"
status: pending
priority: P1
effort: "14h"
dependencies: [3]
---

# Phase 5: Admin CLI and WordNet enrichment

## Goal

The admin drives the whole pipeline from `os-widget pack …` and `os-widget provider …` against the pipeline Worker, including words from a book (extraction stays in the CLI) and offline WordNet enrichment that uploads enriched entries. <!-- Updated: Red Team 2026-12-02 - ingest re-targeted --> `os-widget ingest words|book` is re-targeted at the pipeline, so the CLI only extracts and pushes word lists and nothing in the CLI writes through `POST /vocab/words` any more. Runs in parallel with phase 4 (disjoint files).

## Context

- CLI shape: `crates/cli/src/main.rs` (`Command` enum `:38-47`, `IngestCommand` `:55-77`, `Report` and exit codes `:218-256`: 2 invalid input, 1 other; env-only tokens `:376-380`); HTTP with `ureq` 3.
- Book extraction to reuse: `crates/cli/src/ingest/book.rs:47` `candidates(text, min_length, max) -> Vec<Candidate { word, context }>` (`:24-27`). <!-- Updated: Red Team 2026-12-02 - DRY helpers --> Private helpers to reuse: `read_text` (`crates/cli/src/ingest/mod.rs:256`) and `parse_word_list` (`:41`); they become `pub(crate)`.
- Today's ingest path (to remove): lookups through `Dictionary` (`crates/cli/src/ingest/dictionary.rs:226-358`), batches of 25 to `POST /vocab/words` (`ingest/mod.rs:26`, `post_batch` `:72-96`, `words_url` `:247`). Tests that pin it: `ingest/mod.rs:632,664,934`. Live check that uses it: `scripts/acceptance-vocab.sh:101-202` (criteria 2 and 3).
- API: phase 3 table. Open English WordNet: CC BY 4.0, release `2025-edition`, POS, definitions, examples, IPA ([research](../reports/researcher-261202-2146-translation-providers.md) §4).

## Files

- Modify: `crates/cli/src/main.rs` (subcommands `pack`, `provider`; `ingest words|book` take `--pack`, lose `--dictionary-url`, audio flags and the lookup dry-run), `crates/cli/Cargo.toml` (`flate2`, `quick-xml`, `serde`)
- Modify: `crates/cli/src/ingest/mod.rs` (`read_text`, `parse_word_list` → `pub(crate)`; `words` and `book` become thin wrappers over `pack add-words` / `pack add-book`; remove `post_batch`, `Sink`, `run_candidates` lookup flow and their tests that assert `/vocab/words`)
- Delete: `crates/cli/src/ingest/dictionary.rs` (its pure parts already live in `crates/enrich` since phase 3; the HTTP lookup is no longer used by the CLI)
- Create: `crates/cli/src/pack/mod.rs` (commands, rendering), `crates/cli/src/pack/client.rs` (pipeline HTTP client, env `OS_WIDGET_PIPELINE_SERVER` / `--server`, token only from `OS_WIDGET_PIPELINE_TOKEN`), `crates/cli/src/pack/wordnet.rs` (streaming WN-LMF reader and sense ranking)
- Create: `crates/cli/tests/fixtures/wordnet/sample.xml` (a few entries, incl. one without IPA and one with an antonym)
- Modify: `scripts/acceptance-vocab.sh` (criteria 2 and 3 run `ingest` against the pipeline and read `pack_words` of the target pack)

## Commands

| Command | Does |
|---|---|
| `pack list` / `pack status <slug>` | packs; counts per enrichment and translation status, last failures with reasons, jobs, **sources and licences** (C9 via CLI) |
| `pack create <slug> --name <n> --source-lang en --target vi [--source freedict\|oewn]` | draft pack |
| `pack source <slug> freedict\|oewn` / `pack publish <slug>` / `pack unpublish <slug>` | `PATCH /packs/{slug}` |
| `pack add-words <slug> <file\|-> --origin <o> [--dry-run]` | word list in requests of 1,000 |
| `pack add-book <slug> <book.txt> --origin <o> [--max 50] [--min-length 5] [--dry-run]` | `book::candidates`, sends `{word, context}`; a word already `done` with no context gets the sentence (phase 2) |
| `ingest words <file> [--pack <slug>]`, `ingest book <book.txt> --origin <o> [--pack <slug>]` | same code as `add-words` / `add-book`; default pack `inbox` (draft, freedict, target vi), created on first use; never the published English pack unless named explicitly |
| `pack enrich <slug> [--wordnet <file.xml.gz>] [--dry-run]` | freedict pack: starts the job; oewn pack: requires `--wordnet`, reads pending words via `GET /packs/{slug}/words`, enriches locally, uploads via `POST /packs/{slug}/entries` in 50s |
| `pack translate <slug> --lang vi` | starts the translate job |
| `pack run [--until-idle] [--max <n>]` | `POST /run`, prints what each batch did; <!-- Updated: Red Team 2026-12-02 - CPU fallback driver --> `--until-idle` repeats until the Worker reports idle or `waiting_quota` (default max 200 batches, 1 s apart). This is the designed CPU fallback driver when the pipeline cron is turned off |
| `provider list` / `provider enable\|disable <name>` | quota view (used, threshold, remaining, exhausted until, last error) and the switch |

## WordNet ranking rule (stated)

1. Lemma match on the lowercase written form (multi-word lemmas match with spaces).
2. Primary POS: the lexical entry with the most senses; ties n > v > a (incl. satellites) > r. `pos` written as `noun`/`verb`/`adjective`/`adverb` like Free Dictionary.
3. Top 3 senses in the order OEWN lists them in that entry (inherited Princeton order, frequency-based). Each sense: synset definition; its examples (quotes stripped).
4. `ipa`: the entry's pronunciation, preferring one with no variety or `US`, else the first; none → word `failed` "missing ipa" (the vocab rules require IPA).
5. `synonyms`: other lemmas of the chosen synsets, ≤6, no duplicates; `antonyms`: antonym sense relations, ≤6. No `audio_url`.
6. Every body passes `envelope::check_vocab` locally before upload; failures upload as `{word, error}`.

## Tasks & Steps

1. [ ] Pipeline client: base URL from `--server` or `OS_WIDGET_PIPELINE_SERVER`; token only from `OS_WIDGET_PIPELINE_TOKEN`; map 400 field errors to exit 2, 401/403/5xx to exit 1 with status, like `interpret_response` in `main.rs:413`.
2. [ ] Commands in the table; `--dry-run` prints what would be sent and sends nothing.
3. [ ] Re-target `ingest`: make `read_text` and `parse_word_list` `pub(crate)`; route `ingest words|book` through the `pack` add functions with default pack `inbox`; delete the CLI lookup flow and `dictionary.rs`; replace the tests that asserted `/vocab/words` with tests that assert `POST /packs/{slug}/words` bodies. `cargo test --workspace` passes with no test pinning `/vocab/words` in `crates/cli`.
4. [ ] WordNet reader: stream the gzip XML with `quick-xml`, keep only lemmas in the requested word set and the synsets they reference (two passes over the file, or one pass collecting senses then synsets), so memory stays proportional to the word list.
5. [ ] **[operator]** Download the OEWN `2025-edition` WN-LMF release file outside the repo; record its name and SHA-256 in `reports/phase-05.md`. If the XML has no pronunciations, switch the reader to the release's YAML source files and say so in the report.
6. [ ] Check the ranking rule by hand on 10 common words (`run`, `set`, `light`, `fair`, `bank`, `close`, `fine`, `rest`, `spring`, `match`): the first chosen sense is the common meaning.
7. [ ] Unit tests: clap parsing (no token flag), env resolution, request bodies, rendering of status and provider lists, `run --until-idle` stops on idle and on `waiting_quota`, ranking on the fixture (POS choice, top 3, IPA preference, missing IPA, antonym), dry-run sends nothing.
8. [ ] Update `scripts/acceptance-vocab.sh` criteria 2 and 3 to the pipeline path (needs `OS_WIDGET_PIPELINE_TOKEN`, never printed) and run it once against the deployed Worker.
9. [ ] Live against the deployed Worker: `pack create wordnet-smoke --source oewn`, add 20 words, `pack enrich --wordnet …`; `pack status` shows done/failed with reasons and the OEWN licence; `ingest words` with no `--pack` lands in `inbox` as draft; delete both smoke packs afterwards.

## Verification

- `cargo test --workspace`; `cargo run -p cli -- pack --help` lists the commands; `grep -rn "vocab/words" crates/cli` returns nothing.
- `reports/phase-05.md`: ranking check table (10 words, chosen sense, ok/not), IPA coverage of the 20-word smoke, dry-run transcripts, `acceptance-vocab.sh` output.

## Risk Assessment

| Risk | L x I | Signal | Response |
|---|---|---|---|
| OEWN sense order is not frequency-like | M x M | 3+ of 10 check words pick a rare first sense | stop and ask the owner for a different rule before uploading any WordNet pack |
| IPA missing for many lemmas | M x M | > 20% of the smoke words `missing ipa` | report coverage; ask the owner whether to allow those words to fall back to the Free Dictionary source per word |
| WN-LMF file too large for memory | L x M | RSS > 1 GB while parsing | already streaming; restrict to requested lemmas |
| An owner habit still expects `ingest` to fill the English pack | M x L | words appear in `inbox`, not in `english` | `--pack english` is explicit; setup guide (phase 7) documents it |
| Token typed as a flag or printed | L x H | review finds it in argv/log | token only via env, as for the publish token |

## Rollback

`git revert` the CLI changes (this restores the old `ingest` path, which still works while `POST /vocab/words` exists, i.e. until phase 8); the Worker and data are unaffected. Words uploaded by mistake are removed by deleting the pack (cascade) or resetting their `enrich_status` with SQL.
