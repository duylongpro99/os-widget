---
phase: 1
title: "Input schema and item kinds"
status: completed
priority: P1
effort: "7h"
dependencies: []
---

# Phase 1: Input schema and item kinds

## Goal

One written format for import files (JSON, and the Excel layout that maps onto it), a JSON Schema for editors, shared fixtures, and an envelope that accepts `kind` with `ipa`/`pos` optional for non-words.

## Context

- Envelope today: `crates/envelope/src/vocab.rs` (`VocabBody` requires `ipa`, `pos`; `check_vocab` rules; `VocabTranslation`). Docs: `docs/architecture.md:122-124`.
- Storage: `pack_words.word` is the key, `lower(btrim(word))`; `entry` is the vocab body without `translations`; `pack_word_translations` holds `gloss`, `meanings`, `provider` (schema plan migration).

## Input schema

JSON (`.json`, UTF-8):

```json
{
  "$schema": "https://…/pack-import.schema.json",
  "format": "os-widget/pack-import@1",
  "pack": "english",
  "source_lang": "en",
  "target_lang": "vi",
  "origin": "Oxford Collocations, chapter 3",
  "items": [
    {
      "text": "break the ice",
      "kind": "idiom",
      "ipa": null,
      "pos": null,
      "audio_url": null,
      "context": "He told a joke to break the ice.",
      "synonyms": [],
      "antonyms": [],
      "meanings": [
        { "definition": "to make people feel more relaxed", "examples": ["A game will break the ice."] }
      ],
      "translation": {
        "gloss": "phá vỡ sự ngại ngùng",
        "meanings": [
          { "definition": "làm mọi người bớt ngại ngùng", "examples": ["Một trò chơi sẽ phá vỡ sự ngại ngùng."] }
        ]
      }
    }
  ]
}
```

Rules (each becomes an error naming its path, such as `items[3].translation.meanings[0].examples`):

| Field | Rule |
|---|---|
| `format` | exactly `os-widget/pack-import@1` |
| `pack` | slug of an existing pack |
| `source_lang` | equals the pack's `source_lang` |
| `target_lang` | one of the pack's `target_langs` |
| `origin` | 1 to 200 characters (book, course or list name) |
| `items` | 1 to 2,000 items; no other top-level key except `$schema` |
| `text` | non-blank, one line, at most 200 characters; `lower(btrim(text))` unique in the file; stored as `entry.word` |
| `kind` | `word`, `phrase`, `idiom` or `collocation` |
| `ipa`, `pos` | required non-blank when `kind` is `word`; optional otherwise (a phrasal verb may give `pos`) |
| `audio_url` | optional, `https://` |
| `context`, `synonyms`, `antonyms` | optional; list elements non-blank |
| `meanings` | at least one; `definition` non-blank; `examples` non-blank strings |
| `translation` | required; `gloss` non-blank, one line; `meanings` same count as `meanings`, each with a non-blank `definition` and the same number of `examples` as its source meaning |
| unknown keys | rejected, so a typo is never silently dropped |

Excel (`.xlsx`) maps onto the same JSON:

- Sheet `pack`: column A key, column B value, rows `format`, `pack`, `source_lang`, `target_lang`, `origin`.
- Sheet `items`: header row with exactly `text, kind, ipa, pos, audio_url, context, synonyms, antonyms, gloss, definition, examples, definition_translated, examples_translated`. One row per meaning: a row with `text` starts an item; a row with blank `text` adds a meaning to the item above and must leave the item-level columns (`text` to `gloss`) blank. Cells with several values (`synonyms`, `antonyms`, `examples`, `examples_translated`) hold one value per line (Alt+Enter). Fully blank rows are skipped. A number or date in any cell is an error (cells are text).
- Errors on an Excel file are reported as `items!<row>:<column>` by mapping the JSON path back.

## Files

- Create: `docs/pack-import-format.md` (Vietnamese; the two tables above, the Excel layout, three worked items: word, idiom, collocation)
- Create: `docs/schemas/pack-import.schema.json` (draft 2020-12; the rules a schema can express; cross-field counts are noted as checked by the server)
- Create: `crates/envelope/tests/fixtures/pack-import/valid/*.json` and `invalid/*.json` (one file per rule; each invalid file has `"_expect": "<path>"` stripped before use) and `README.md` listing them
- Modify: `crates/envelope/src/vocab.rs` (`kind: Kind` with `#[serde(default)]` = `Word`; `ipa`, `pos` become `Option<String>` skipped when `None`; `check_vocab` requires them only for `Word`), its tests
- Modify: `crates/cli/src/ingest/*.rs` and `crates/worker/src/*.rs` only where they read `body.ipa`/`body.pos` (compile fixes; ingest still always sets them)
- Modify: `docs/architecture.md` §4 `vocab` rules (line ~122)

## Tasks & Steps

1. [x] Write `docs/pack-import-format.md` and the JSON Schema from the tables above.
2. [x] Fixtures: valid word, idiom, collocation, phrase with `pos`; invalid one per rule in the table (including direction mismatch, duplicate key, count mismatch, unknown key, word without `ipa`).
3. [x] Envelope: add `Kind`; make `ipa`/`pos` optional; old bodies (no `kind`) decode as `word` and serialize byte-identically (test with a stored body from `pack_words`).
4. [x] Rust test: every fixture validates or fails against the JSON Schema as expected (`jsonschema` as dev-dependency of `envelope`); every item of every valid fixture, mapped to a `VocabBody` with its translation, passes `check_vocab`.
5. [x] `cargo test --workspace`.

## Verification

- `cargo test -p envelope`, then `cargo test --workspace`.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| Making `ipa` optional changes stored or sent bodies | serialization test differs | `skip_serializing_if = "Option::is_none"`; existing bodies always have both |
| Old app builds drop cards without `ipa` | idiom card missing on an old build | phase 5 ships before the first non-word import goes live (phase 6 order) |
