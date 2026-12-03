---
phase: 4
title: "Translation providers and quota rotation"
status: pending
priority: P1
effort: "15h"
dependencies: [1, 3]
---

# Phase 4: Translation providers and quota rotation

## Goal

The translate step: each batch picks the first enabled provider (by `rank`) with headroom, reserves characters before calling, translates every claimed word whole (gloss with the phase 1 method, all definitions, all examples), reconciles the billed count, and turns provider limit errors into `exhausted` or `waiting_quota` without losing a word.

## Context

- Provider facts: [research](../reports/researcher-261202-2146-translation-providers.md) comparison table and §1 (endpoints, auth headers, batch limits, error codes, counting rules, alignment format and character-offset caveat).
- Gloss method and rank: `reports/gloss-spike.md` (phase 1), stored in `translation_quota.gloss_method` / `rank`; the measured characters per word become `min_chars` for `pipeline_claim`.
- SQL contract: phase 2 (`pipeline_claim` with per-word `version`, `quota_reserve` returning the period, `quota_adjust(provider, period_start, delta)`, `quota_exhaust`, `pipeline_translate_apply`, `pipeline_job_wait`).
- Output shape and checks: `envelope` translation types from the schema plan (`body.translations.<lang>.gloss` non-blank single line; `meanings` same length and example counts as the source; optional `provider`).
- Subrequest counting: `crates/pipeline-worker/src/batch.rs` `subrequests(step, provider, n)` from phase 3; each RPC is one fetch.

## Files

- Create: `crates/pipeline-worker/src/translate/mod.rs` (plan strings per word, provider loop, assemble and validate results), `translate/azure.rs`, `translate/google.rs`, `translate/deepl.rs`, `translate/gloss.rs` (pure: alignment parsing, span mapping, candidate choice), `translate/limits.rs` (pure: error → action, character counting)
- Modify: `crates/pipeline-worker/src/batch.rs` (dispatch `translate`; claim with both steps; per-provider subrequest counts), `crates/pipeline-worker/wrangler.toml` (vars `PIPELINE_TRANSLATE_BATCH = "10"`, `PIPELINE_MIN_WORD_CHARS` from phase 1)

## Design

- **Strings per word:** the gloss unit (method-dependent), then `meanings[i].definition` and `meanings[i].examples[j]` in order; translated strings map back by index. Source language from the pack's `source_lang`, target from the job's `lang`.
- **Gloss methods:** `lookup_alignment` (Azure): `dictionary/lookup` (≤10 words per call) plus the first example (or the entry's `context`) translated with `includeAlignment=true` in the same translate call that already carries the examples; pick the lookup candidate whose `posTag` matches `pos` and that appears in the aligned target span, highest `confidence`; else the aligned span; else the top POS-matching candidate; else `word_pos`. `word_pos`: translate `<word> (<pos>)`, drop a trailing parenthesised part. `context` (DeepL): one request per word with `context` = example or definition (context is not billed).
- **Counting:** code points of every string sent (Google: an empty string counts 1; Azure: lookup text counts). <!-- Updated: Red Team 2026-12-02 - one reservation per batch --> One `quota_reserve` per batch for the whole estimate (also for DeepL's per-word calls), keeping the returned `period_start`; one `quota_adjust(provider, period_start, billed − reserved)` at the end (Azure `X-metered-usage` summed; DeepL `billed_characters` summed with `show_billed_characters=true`; Google local count, no adjust needed). A call rejected with a limit or 429 status refunds its part; a network or 5xx failure keeps it (it may have been billed). Adjustments for a period that has since rolled are dropped by SQL.
- **Limit handling:**

| Answer | Action |
|---|---|
| Azure `403001`, DeepL `456` | `quota_exhaust(provider, next period start)`; words stay pending; next run uses the next provider |
| Google 403 with reason `dailyLimitExceeded` | `quota_exhaust(provider, next 08:00 UTC)` (after midnight Pacific in both PST and PDT) |
| 429 any provider | refund; release lease; retry next run |
| 401/403 other (bad key) | `quota_exhaust(provider, now + 1 h, "auth")`; visible in `GET /providers` |
| 5xx / network | words `retry` (attempts + 1) |
| no provider with headroom | `pipeline_job_wait` → `waiting_quota`; `pipeline_claim` resumes it only when a provider has headroom ≥ `min_chars` (period roll or re-enable) |
| word changed since claim (version differs) | SQL counts it `retry`; it is translated again from the new entry |

- <!-- Updated: Red Team 2026-12-02 - recomputed subrequest budget --> **Subrequest budget (limit 50, cap 45):** fixed per translate batch = claim 1 + providers 1 + up to 3 reserve attempts + apply 1 + wait/exhaust 1 = 7. Azure: + `ceil(n/10)` lookups + 1 translate (chunked at 1,000 elements / 50,000 chars) + 1 adjust → 9 + `ceil(n/10)`. Google: + `ceil(strings/128)` calls → 7 + `ceil(strings/128)`. DeepL: + n context calls + 1 bulk + 1 adjust → 9 + n, so n ≤ 36. Batch size = `min(PIPELINE_TRANSLATE_BATCH, max n with subrequests(provider, n) ≤ 45)`, computed after the provider is chosen.
- **Validation before apply:** each word's result is checked with the envelope translation rules on a copy of its entry; a failing word is `failed` with the field path. Each result carries the claimed `version`. No LLM endpoint or model flag is used anywhere; DeepL `model_type` is left unset (the owner accepted the DeepL model risk).

## Tasks & Steps

1. [ ] `gloss.rs` pure functions and tests: parse `proj` pairs; map source character ranges with `char_indices` (test with Vietnamese diacritics, NFC); find the headword token in the example (exact or inflected prefix, case-insensitive); candidate choice in the order above; empty alignment fallbacks.
2. [ ] `limits.rs` pure functions and tests: status/body → action table above for each provider (fixture bodies from the research sources); code-point counting incl. Google empty string.
3. [ ] Three adapters with one signature `translate(words, lang, method) -> Result<Translated, ProviderError>`; fixture tests for request bodies (headers: `Ocp-Apim-Subscription-Key`, `X-goog-api-key`, `Authorization: DeepL-Auth-Key`; Google `format: "text"`) and response mapping back to fields.
4. [ ] `translate/mod.rs`: provider loop over `pipeline_providers()` in rank order, one `quota_reserve` per batch, results assembled per word with `version`, envelope check, `pipeline_translate_apply`, one `quota_adjust`; log `pipeline.batch step=translate lang=<l> provider=<p> done= failed= retry= chars=`.
5. [ ] <!-- Updated: Red Team 2026-12-02 - per-provider cap tests --> `batch.rs`: dispatch by job step; claim both steps; `subrequests(translate, provider, n)` per provider with a unit test each (Azure, Google, DeepL incl. the n ≤ 36 bound) and a test that the chosen batch size never exceeds 45 subrequests.
6. [ ] **[operator]** Secrets in `crates/pipeline-worker`: `AZURE_TRANSLATOR_KEY`, `GOOGLE_TRANSLATE_API_KEY`, `DEEPL_API_KEY` (from the phase 1 Keychain items); var `AZURE_TRANSLATOR_REGION` only if the resource is not Global. Re-check the Google daily quota (15000) before enabling Google.
7. [ ] Deploy; enable one provider at a time with `PATCH /providers/{name}`; translate a draft smoke pack of 5 enriched words per provider; record per-provider output, `chars_used` and the provider dashboard's count in `reports/phase-04.md`.
8. [ ] <!-- Updated: Red Team 2026-12-02 - CPU gate on enforced signal --> CPU: tail 10 translate batches per provider. **Gate:** every invocation `outcome: ok`, no `exceededCpu`; report CPU ms without gating on it.

## Verification

- `cargo test --workspace` (gloss, limits, adapters, subrequest caps).
- Smoke: every smoke word has `status = done`, gloss and full `meanings`, `provider` set; `chars_used` within 2% of each dashboard (Azure, DeepL) or equal to the local count (Google).
- With all providers disabled, a translate job becomes `waiting_quota`; re-enabling one resumes it at the next run.

## Risk Assessment

| Risk | L x I | Signal | Response |
|---|---|---|---|
| Google bills | L x H | budget e-mail; dashboard > our counter | disable Google row at once; compare counters; the console daily cap is the hard stop |
| Counter drifts below the real usage | M x M | dashboard > `chars_used` by > 2% | lower that row's `stop_ratio` (config) and fix counting before re-enabling |
| Azure alignment missing or wrong unit | M x M | many glosses from fallback in smoke | fallback chain already covers it; the CSV review catches the rest |
| Cloudflare stops translate batches for CPU | M x H | `exceededCpu` | lower `PIPELINE_TRANSLATE_BATCH`; then the phase 3 fallback (CLI-driven `pack run --until-idle`, cron off); at 2 words still failing → stop and ask |
| Subrequest limit hit | L x M | "Too many subrequests" error | per-provider cap tests; the margin of 5 |
| Azure Dictionary Lookup seen as data extraction (AUP) | L x M | Microsoft notice | one lookup per headword of our own list only; switch gloss method to `word_pos` by config |
| DeepL terms enforcement or LLM concern | M x M | owner changes mind, DeepL notice | `PATCH /providers/deepl {enabled:false}`; no deploy |

## Rollback

Disable all three provider rows (no deploy) to stop translation instantly; or redeploy the phase 3 Worker build. Wrong translations of a pack are reset by setting that pack's `pack_word_translations` rows for the language back to `pending` with SQL (reviewed fields are kept by the apply function).
