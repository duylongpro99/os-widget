---
phase: 4
title: "CLI pack commands and Excel reader"
status: completed
priority: P1
effort: "11.5h"
dependencies: [3]
---

# Phase 4: CLI pack commands and Excel reader

## Goal

`os-widget pack …` creates and inspects packs, writes templates, and imports `.json` or `.xlsx` files, showing SQL's errors mapped to Excel rows and columns. `os-widget ingest words|book` is removed, so import is the only writer of pack items (owner, 2026-12-12).

## Context

- CLI shape: `crates/cli/src/main.rs` (`Command` enum, `Report`, exit codes 2 invalid input / 1 other, env-only tokens); HTTP with `ureq` 3; server and publish token from `OS_WIDGET_SERVER` (or `--server`) and `OS_WIDGET_PUBLISH_TOKEN` through `resolve_server`/`resolve_token` in `main.rs:369-380` (today also used by `ingest/mod.rs:239-251`).
- Ingest to remove: `crates/cli/src/ingest/{mod,dictionary,book,stopwords}.rs`; in `main.rs` the module line `:7`, `Command::Ingest`, `IngestArgs`, `IngestCommand` and their arg structs (`:46-160` area), the dispatch `:267-272`, the doc line `:4-5`, the tests `:733-888` area (`ingest_words_*`, `ingest_book_*`, the `unreachable!` arms naming `Ingest` at `:490`); fixtures `crates/cli/tests/fixtures/book/` and `crates/cli/tests/fixtures/dictionary/`; criteria 2 and 3 of `scripts/acceptance-vocab.sh` (usage and cleanup notes in the header `:5-29`, the `english_words`/run-start/`ingest` helper block `:120-135`, the cleanup of `acceptance*` words, the criteria `:174-232`).
- The HTTP test stub `FakeServer` lives in `ingest/mod.rs` tests (`:466-…`); move it to the pack tests before deleting the module.
- Format: phase 1 "Input schema".

## Files

- Create: `crates/cli/src/pack/mod.rs` (commands, rendering), `pack/client.rs` (routes of phase 3), `pack/xlsx.rs` (Excel → import JSON with a row/column map; template writer)
- Modify: `crates/cli/src/main.rs` (`pack` subcommand), `crates/cli/Cargo.toml` (`calamine` to read, `rust_xlsxwriter` to write the template)
- Create: `crates/cli/tests/fixtures/pack-import/*.xlsx` (built by a test helper from the JSON fixtures, so they never drift)
- Delete: `crates/cli/src/ingest/` (4 files), `crates/cli/tests/fixtures/book/`, `crates/cli/tests/fixtures/dictionary/`
- Modify: `scripts/acceptance-vocab.sh` (drop criteria 2 and 3 and the `ingest` helper; usage text lists 4 and 5 only; shared with the web-app plan's phase 7, whichever merges second rebases)

## Commands

| Command | Does |
|---|---|
| `pack list` | slug, name, `source → targets`, status, item counts |
| `pack status <slug>` | the same plus per-language translation counts and sources |
| `pack create <slug> --name <n> --source en --target vi[,ja] [--source-note "<name>\|<url>\|<license>"]` | draft pack |
| `pack targets <slug> vi,ja` / `pack publish <slug>` / `pack unpublish <slug>` | `PATCH` |
| `pack template <path.xlsx\|path.json> [--pack <slug>]` | template with one word, one idiom, one collocation; header filled from the pack when given |
| `pack import <file> [--dry-run]` | convert Excel if needed, send, print `added/updated/unchanged/other_langs_reset` or the error list; exit 2 on errors |

Error display: JSON files show the path (`items[3].translation.gloss`); Excel files show `items!R12 (gloss)`, using the map built while reading. Excel structure errors (missing sheet, wrong header, item-level cell on a continuation row, non-text cell) are reported by the CLI before sending, since SQL never sees the sheet.

## Tasks & Steps

1. [x] Excel reader and template writer; round trip test: each JSON fixture → xlsx → JSON equals the original.
2. [x] Commands and client; tests with a local HTTP stub for each route and for 401/403/413/422.
3. [x] Manual run against local Worker + Supabase: template → fill → dry run → import → re-import (all unchanged).
4. [x] Remove `ingest`: move `FakeServer` into `pack` tests first; delete the module, its fixtures, the `Command::Ingest` variant with its arg types, dispatch and tests; drop the `IngestArgs`/`Ingest` arms from the remaining tests. New test in `main.rs`: `Cli::try_parse_from(["os-widget", "ingest", "words", "x.txt"])` is an error of kind `InvalidSubcommand`; `os-widget --help` does not list `ingest`.
5. [x] `scripts/acceptance-vocab.sh`: remove criteria 2 and 3; `bash -n` passes; running it with no criterion runs 4 and 5.
6. [x] `cargo test --workspace`; `git grep -nE 'ingest|vocab/words' -- crates/cli scripts` finds only the rejection test.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| Excel stores numbers/dates for cells like "1984" | import shows a number cell error | the error says to format the column as Text; template sets text format |
| A dependency was used only by ingest | `cargo build` warns or `cargo machete` lists it | none is today (`envelope`, `serde_json`, `clap`, `ureq` are all used by `publish`); recheck after deleting |
| Line breaks in cells differ (`\r\n`) | example counts off by one | normalize line endings, trim, drop blank lines |
