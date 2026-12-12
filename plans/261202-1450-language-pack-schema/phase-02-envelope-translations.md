---
phase: 2
title: "Envelope translations field"
status: completed
priority: P1
effort: "2h"
dependencies: []
---

# Phase 2: Envelope translations field

## Goal

The shared Rust type for a vocab body accepts, validates and round-trips an optional `translations` map, so the
pipeline plan can write it and the web-app plan can rely on its shape.

## Context

- `crates/envelope/src/vocab.rs:7-31` (`VocabBody`, `Meaning`), `check_vocab` at `:44-66`.
- Unknown keys are silently dropped (no `deny_unknown_fields`), and the Worker stores re-serialized bodies, so
  without this field `translations` would be stripped at `POST /vocab/words`
  (`crates/worker/src/vocab.rs:196-202` locks that in).
- The one `VocabBody` struct literal is `crates/cli/src/ingest/dictionary.rs:94` (`:389` is a helper calling
  `map_entry`, no literal).

## Shape

```json
"translations": {
  "vi": {
    "gloss": "sự tình cờ may mắn",
    "meanings": [
      { "definition": "…", "examples": ["…"] }
    ],
    "provider": "azure"
  }
}
```

`provider` is optional (`azure`, `google`, `deepl` or absent); the app needs it because Google's terms require a
"Translated by Google" notice wherever Google output is shown. Rules in `check_vocab`: each key matches `^[a-z]{2,3}$`; `gloss` is non-blank and single-line; `meanings` has
the same length as the source `meanings`, and each translated meaning has a non-blank `definition` and the same
number of `examples` as its source meaning. Errors name the field, for example
`body.translations.vi.meanings[1].examples`.

## Files

- Modify: `crates/envelope/src/vocab.rs` (add `VocabTranslation`, `TranslatedMeaning`, the field with
  `#[serde(default, skip_serializing_if = "BTreeMap::is_empty")]`, checks)
- Modify: `crates/envelope/src/lib.rs` (re-export the new types if the crate re-exports vocab types)
- Modify: `crates/envelope/tests/vocab.rs`
- Modify: `crates/cli/src/ingest/dictionary.rs` (struct literals get `translations: Default::default()`)

## Tasks & Steps

1. [x] Add the types and field. `BTreeMap` keeps serialization order stable.
2. [x] Extend `check_vocab` with the rules above.
3. [x] Tests: body without `translations` serializes exactly as before (no new key); valid `vi` round-trips;
   each rule rejects with the right field path; unknown keys inside a translation are dropped like elsewhere.
4. [x] Confirm the Worker test `stored_words_are_the_decoded_bodies` still passes. A `translations` map sent to
   `POST /vocab/words` decodes and is validated here, but SQL strips it from storage (phase 1), so translations
   only ever come from `pack_word_translations`. <!-- Updated: Red Team 2026-12-02 - stripped on write -->

## Verification

- `cargo test --workspace`
- `cargo build -p worker --target wasm32-unknown-unknown --release` (or `worker-build --release` in
  `crates/worker`) still builds.

## Risk Assessment

- Existing bodies change shape: guarded by the "no new key when empty" test; the SQL side already omits the key
  when there is no translation.
