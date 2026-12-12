---
phase: 4
title: "CLI pack commands and Excel reader"
status: pending
priority: P1
effort: "10h"
dependencies: [3]
---

# Phase 4: CLI pack commands and Excel reader

## Goal

`os-widget pack …` creates and inspects packs, writes templates, and imports `.json` or `.xlsx` files, showing SQL's errors mapped to Excel rows and columns.

## Context

- CLI shape: `crates/cli/src/main.rs` (`Command` enum, `Report`, exit codes 2 invalid input / 1 other, env-only tokens); HTTP with `ureq` 3; server and publish token as `ingest` reads them today.
- Format: phase 1 "Input schema".

## Files

- Create: `crates/cli/src/pack/mod.rs` (commands, rendering), `pack/client.rs` (routes of phase 3), `pack/xlsx.rs` (Excel → import JSON with a row/column map; template writer)
- Modify: `crates/cli/src/main.rs` (`pack` subcommand), `crates/cli/Cargo.toml` (`calamine` to read, `rust_xlsxwriter` to write the template)
- Create: `crates/cli/tests/fixtures/pack-import/*.xlsx` (built by a test helper from the JSON fixtures, so they never drift)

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

1. [ ] Excel reader and template writer; round trip test: each JSON fixture → xlsx → JSON equals the original.
2. [ ] Commands and client; tests with a local HTTP stub for each route and for 401/403/413/422.
3. [ ] Manual run against local Worker + Supabase: template → fill → dry run → import → re-import (all unchanged).
4. [ ] `cargo test --workspace`.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| Excel stores numbers/dates for cells like "1984" | import shows a number cell error | the error says to format the column as Text; template sets text format |
| Line breaks in cells differ (`\r\n`) | example counts off by one | normalize line endings, trim, drop blank lines |
