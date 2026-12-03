---
title: Cook the language pack schema
date: 2026-12-03
summary: Phases 1 and 2 of the language pack schema plan done and reviewed; the live push waits on the operator
---

# Cook the language pack schema

# Cook the language pack schema

## What happened

Cooked plans/261202-1450-language-pack-schema on 2026-12-03. Phases 1 and 2 are done; phase 3 is half done.

Phase 1: supabase/migrations/20261203000000_language_packs.sql creates language_packs, pack_words and
pack_word_translations, seeds a published "english" pack (target vi), copies vocab_words into it with an
in-migration count check (words and contexts), then drops vocab_words. vocab_upsert and vocab_tick keep their
signatures; pack_word_body and pack_counts are new; all of them are service_role only. The rollback is
supabase/rollback/20261203000000_language_packs.down.sql.

Rehearsed locally on live-shaped data: the copy has zero field differences, item bodies are byte-identical, the
rollback restores vocab_words exactly, and the original 69 tests pass on the rolled-back schema. 120 pgTAP
assertions pass (69 ported + 51 new), `cargo test --workspace` passes, the wasm Worker build is OK.

Phase 2: envelope VocabBody gains an optional `translations` BTreeMap (skipped when empty), with validation and
precise error paths such as `body.translations.vi.meanings[1].examples`.

Phase 3: docs (architecture 3.2 and 4.4; setup-guide Worker secret and a new section 6 on migrations and backup)
and scripts are done. acceptance-vocab.sh now removes only the words it created during the run; usage-report.sh
counts the pack tables.

## Decisions from the review

The code-reviewer found no blockers. Two findings were real and got fixed:

- An exclusive lock on vocab_words during the copy and drop. Without it a cron tick or an ingest landing mid-copy
  loses a write.
- The contract rules (strip translations from entry, reset translations to pending when an entry changes, prune
  reviewed_fields) moved out of vocab_upsert into triggers on pack_words. Living in one function meant any other
  writer, such as the coming web app or pipeline, would silently skip them. Triggers make every writer obey.

An unrelated pre-existing .gitignore change (`.claude/*` and `.agentkit`) was flagged by the review and left
untouched on purpose; it is not part of this plan.

## Lessons

- `LOCK TABLE` at the top level of a Supabase CLI migration fails with
  `LOCK TABLE can only be used in transaction blocks`. The CLI sends the file as one batch in an implicit
  transaction, which Postgres does not count as a block. Putting the LOCK inside the DO block works and the lock
  holds until commit. Annoying, because the obvious placement looks correct and only breaks on apply.
- A test that inserts a row and calls a stable function in the same statement cannot see that row: the stable
  function uses the statement's snapshot. Split it into two statements. Cost a confused round of "why is the
  count zero" before the snapshot rule clicked.
- The rehearsal (copy, compare, roll back, rerun the old suite) was worth it: it is the only evidence the
  destructive drop of vocab_words is reversible.

## Next steps

The live steps are pending and belong to the operator, because this machine is not linked to the live Supabase
project: link, backup dump, migration-list gate, `db push`, Worker deploy, acceptance run, tick check, usage
report, acceptance report. Do not push without the backup dump and the migration-list gate; the migration drops
vocab_words.

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.
