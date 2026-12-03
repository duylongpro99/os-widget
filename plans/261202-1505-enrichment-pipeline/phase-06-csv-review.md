---
phase: 6
title: "CSV review export and import"
status: pending
priority: P1
effort: "9h"
dependencies: [4, 5]
---

# Phase 6: CSV review export and import

## Goal

The admin exports a pack's translations for one language as CSV (one row per field), edits them in a spreadsheet and imports the file back: only changed rows are written and marked reviewed, re-translation never overwrites them, and any malformed row rejects the whole file with line numbers (criterion 7b).

## Context

- `pack_word_translations.reviewed_fields text[]` (schema plan) and `pipeline_translate_apply` keeping reviewed paths (phase 2).
- Worker CPU rule (plan Decisions): the Worker never parses bulk data. Export is built in SQL and streamed; import rows are parsed by the client and validated by SQL in one transaction.
- CLI patterns: `crates/cli/src/pack/*` (phase 5).

## CSV format

Header `word,field,source,translation,provider,status`; UTF-8; every field quoted, `"` doubled; the CLI writes a UTF-8 BOM so spreadsheets open it correctly and accepts files with or without it. `field` is `gloss`, `meanings[i].definition` or `meanings[i].examples[j]` (0-based). `source` is the English text (the headword for `gloss`). `status` is `machine` or `reviewed`. Rows only for words whose translation is `done`, ordered by word then field order. On import, `provider` and `status` are informational and ignored.

<!-- Updated: Red Team 2026-12-02 - CSV formula injection --> **Formula guard:** on export, a `source` or `translation` cell that starts with `=`, `+`, `-`, `@`, a tab or a carriage return gets a leading `'`, so a spreadsheet never evaluates it. On import, exactly one leading `'` is stripped from those two cells when the next character is one of those six, before any comparison; any other leading `'` is kept as text.

<!-- Updated: Red Team 2026-12-02 - import CLI-only --> Import is CLI-only (owner decision); the web offers the export download only (phase 8).

## Files

- Create: `supabase/migrations/20261205000002_translation_review.sql` (`pipeline_export_csv(p_slug, p_lang) returns text`, `pipeline_import(p_slug, p_lang, p_rows jsonb) returns jsonb`; grants `service_role` only)
- Create: `supabase/tests/pipeline_review.test.sql`
- Create: `supabase/rollback/20261205000002_translation_review.down.sql` (drops the two functions only) <!-- Updated: Red Team 2026-12-02 - scoped down script -->
- Modify: `crates/pipeline-worker/src/lib.rs`, `src/api.rs` (two routes)
- Modify: `crates/cli/src/pack/mod.rs` (`pack export`, `pack import`), `crates/cli/Cargo.toml` (`csv`)
- Create: `crates/cli/src/pack/review.rs` (CSV read/write, local shape checks), fixtures under `crates/cli/tests/fixtures/review/`

## Import rules (`pipeline_import`)

- Input rows `[{line, word, field, source, translation}]`. Every row is checked before anything is written; the result is either `{"errors": [{"line", "reason"}]}` with no write, or `{"changed", "unchanged"}`.
- Errors: unknown word or word not translated (`done`) in that language; field path invalid or out of range for the stored entry; `source` differs from the current source text ("source changed since export"); blank translation; line break in a `gloss`; the same `(word, field)` twice.
- A row whose translation equals the stored value is unchanged. A changed row writes the value at its path and adds the path to `reviewed_fields`; `updated_at` is set. Provider stays as stored (it records who produced the machine text).

## Tasks & Steps

1. [ ] Migration with both functions; export quotes every field in SQL (`'"' || replace(x, '"', '""') || '"'`), newline-separated, header first.
2. [ ] pgTAP: export of a fixture pack equals an expected text; <!-- Updated: Red Team 2026-12-02 - formula fixtures --> one fixture value per guarded first character (`=`, `+`, `-`, `@`, tab, CR) is exported with a leading `'` and imports back as unchanged; a value that really starts with `'` round-trips intact; import of unchanged rows → 0 changed; one edited row → 1 changed and path in `reviewed_fields`; a re-apply of a machine translation (`pipeline_translate_apply`) keeps it; each error class returns its line and writes nothing (row counts and `updated_at` unchanged); duplicate rows rejected; `anon` cannot execute either function.
3. [ ] Worker: `GET /packs/{slug}/translations/{lang}` calls the export RPC and returns the body stream with `content-type: text/csv; charset=utf-8` without parsing it; `POST /translations/import` forwards the request body verbatim as the RPC arguments (`{"p_slug", "p_lang", "p_rows"}`), so PostgREST validates argument names; 400 from PostgREST maps to 400.
4. [ ] CLI `pack export <slug> --lang vi [-o file]` (BOM + CSV); `pack import <slug> --lang vi <file> [--dry-run]`: parse with the `csv` crate, line number = the record's starting line (header is line 1); local checks (header, 6 columns, BOM, invalid UTF-8) report every bad line and send nothing (exit 2); server errors print `line N: reason` and exit 2; success prints `changed N, unchanged M`.
5. [ ] CLI tests: round trip of a fixture with quotes, commas, a newline inside an example and Vietnamese text; BOM present and absent; a malformed fixture names the right lines; the formula-guard fixtures (one per guarded character) survive export → spreadsheet-style re-save → import unchanged.
6. [ ] <!-- Updated: Red Team 2026-12-02 - migration order gate --> **Push gate** as in phase 3 step 8 (merge `main`; no remote-only versions; rehearse the live order locally if other plans pushed since; dry-run lists only `20261205000002_translation_review.sql`, else stop and coordinate). Rehearse the down script locally. **[operator]** last-resort dump outside the repo, then push; deploy the pipeline Worker.
7. [ ] Live on the smoke pack: export, edit two cells in Numbers or Excel, import → `changed 2`; import again → `changed 0`; reset that word's translation to `pending` and `pack run` → the two edited fields keep the admin text; a file with one broken row → error with its line, nothing written.
8. [ ] Measure export time and Worker CPU for the smoke pack and for a synthetic 2,000-word local pack (`supabase start`) to confirm the stream does not cost Worker CPU.

## Verification

- `supabase test db`, `cargo test --workspace`.
- `reports/phase-06.md` with the live transcript (no tokens) and CPU numbers.

## Risk Assessment

| Risk | L x I | Signal | Response |
|---|---|---|---|
| Spreadsheet mangles encoding or quotes | M x M | import reports many "source changed" lines | BOM on export; the "source changed" check stops silent corruption; document "save as CSV UTF-8" in the setup guide |
| Large export slow in SQL | L x M | export > 10 s for 5,000 words | page the export by word range (`after`, `limit`) in SQL and CLI |
| Body forwarded verbatim carries extra arguments | L x L | PostgREST 404/400 | admin-only route; fixed RPC name; PostgREST rejects unknown argument names |
| A cell executes as a formula in the admin's spreadsheet | L x M | formula fixture fails | leading `'` guard on export, exact strip on import |

## Rollback

Disable the two routes by redeploying the phase 4 Worker build; run `supabase/rollback/20261205000002_translation_review.down.sql` (two functions, no table changes). No dump restore. Reviewed values written by a bad import are restored from the pre-import export file by importing it again.
