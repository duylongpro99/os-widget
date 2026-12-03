---
title: Plan the multi-user web app and language packs
date: 2026-12-02
summary: "Brainstorm, research, three plans and a red-team review for going multi-user with language packs and a no-LLM translation pipeline"
---

# Plan the multi-user web app and language packs

## What happened

The owner asked for a web app with Clerk (Google only, one admin), language packs, per-user no-repeat and known
words, and a per-user translation language. Inspection showed the PRD listed multi-user as out of scope and that
no translation existed at all: cards were English because the Free Dictionary API is English-English.

The brainstorm (plans/reports/brainstorm-261202-1525-multi-user-language-packs.md) settled on three plans:

- plans/261202-1450-language-pack-schema (runs first, owns the shared data contract)
- plans/261202-1503-multi-user-web-app (Clerk, devices, per-user sending, app linking)
- plans/261202-1505-enrichment-pipeline (separate Worker, CLI-driven, Azure/Google/DeepL rotation, CSV review)

Two research reports and a scout report fed the plans. Four red-team reviewers read all three plans together;
37 raw findings merged to 15 accepted and 2 rejected.

## Decisions

- Pre-translate into the dataset; never translate at send or display time; no LLM.
- Rotate Azure F0, Google v2 and DeepL Free with an own 95% character cap. The owner kept DeepL although its
  terms forbid building bilingual dictionaries; every provider can be disabled by a settings row.
- Support both Free Dictionary (CC BY-SA) and Open English WordNet (CC BY 4.0).
- Clerk development instance first; production waits for an owned domain.
- Realtime signals on a secret per-user broadcast topic, rotated on device revoke.
- CSV export on the web, import only in the CLI.
- GET /me returns the Supabase URL and publishable key so new users only type the Worker URL.

## Lessons from the red team

The worst risks sat at the seams between plans: the deploy window (the dedupe constraint swap would break the old
Worker), migration ordering across parallel worktrees, full-dump rollbacks erasing the other plan's state, and a
second writer (vocab_upsert) silently invalidating finished translations. CPU gates set below the measured
baseline would have stopped both plans on their own rule.

## Next steps

Cook the schema plan first; the pipeline plan's phase 1 (provider accounts, terms, 20-word gloss spike) can start
now because it touches no shared code.

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.
