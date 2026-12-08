---
phase: 1
title: "Gloss spike and provider accounts"
status: pending
priority: P1
effort: "5h"
dependencies: []
---

# Phase 1: Gloss spike and provider accounts

## Goal

Open the three provider accounts with no way to bill, record their terms and period resets, and let the owner choose the gloss method per provider by grading 20 real words. Needs no shared code; starts immediately, in parallel with the schema plan.

## Context

- Methods (owner): (a) Azure Dictionary Lookup + `includeAlignment` on the example; (b) word + POS alone; (c) DeepL `context` parameter. Research: [provider report](../reports/researcher-261202-2146-translation-providers.md) §1, §2 (endpoints, auth headers, alignment format `srcStart:srcEnd-tgtStart:tgtEnd`, inclusive character offsets).
- Words: the live vocabulary (`vocab_words` before the schema migration, `pack_words` of pack `english` after). Read with `SUPABASE_DB_URL` from the environment, never printed.

## Files

- Create: `plans/261202-1505-enrichment-pipeline/spike/gloss-spike.sh` (bash + curl + jq; keys read from Keychain into variables inside the command, never echoed)
- Create: `plans/261202-1505-enrichment-pipeline/reports/gloss-spike.csv` (one row per word; graded by the owner)
- Create: `plans/261202-1505-enrichment-pipeline/reports/gloss-spike.md` (method definitions, scores, decision, character counts)
- Create: `plans/261202-1505-enrichment-pipeline/reports/provider-accounts.md` (account facts only, no keys)

## Tasks & Steps

1. [ ] **[operator]** Azure: create a Translator resource, tier F0, region Global. Store the key in Keychain service `os-widget-azure-translator-key`. Record in the report the resource region and the day the F0 monthly quota resets (portal "Metrics"/"Pricing tier" page).
2. [ ] **[operator]** Google: one project, enable Cloud Translation API, create an API key restricted to that API only, store it in Keychain `os-widget-google-translate-key`. In IAM & Admin > Quotas set "Characters sent to general model per project per day" (v2 Basic counts here) to **15000**. Create a budget of 1 USD with e-mail alerts at 50% and 100%. Screenshot the quota value into the report (value only).
3. [ ] **[operator]** DeepL: open API Free, store the key (ends in `:fx`) in Keychain `os-widget-deepl-key`. Record the plan name shown, its monthly character limit and its reset day (account usage page).
4. [ ] **[operator]** Read the current terms of the three providers and write in `provider-accounts.md`: commercial use of stored output, attribution duty (Google "Translated by Google"), data retention, account-multiplying bans. Mark DeepL §8.1.1 f and §3.3.2 as accepted by owner decision.
5. [ ] Pick 20 words deterministically: the first 15 by `word` order that have at least one example, plus the first 5 that have none (the no-example fallback path). Export `word, pos, first definition, first example or context` to the spike input.
6. [ ] Write `gloss-spike.sh` producing five columns per word: `a_azure` (lookup candidates filtered by `posTag`, intersected with the aligned span of the word in the translated example; no example → top POS-matching candidate), `b_azure` (top POS-matching lookup candidate, no sentence), `b_google` and `b_deepl` (translate `<word> (<pos>)` and drop a trailing parenthesised part), `c_deepl` (translate `<word>` with `context` = example, or the definition when there is no example). Map alignment offsets with character indices, not bytes. Record characters billed per call.
7. [ ] Also translate the full payload (gloss + all definitions + all examples) of 5 of the words with Azure and record characters per word, to check the planning estimate of ~500 characters per word.
8. [ ] **[owner]** Grade every cell good / poor in `gloss-spike.csv` by eye.
9. [ ] Write `gloss-spike.md`: score per column, the chosen method per provider (Azure: a or b; Google: b; DeepL: c or b), the provider rank for rotation, and the measured characters per word.

## Decision rule (pre-agreed)

- Per provider, the method with more "good" wins; a tie takes the cheaper method in characters.
- Rank: Azure first (largest quota) unless another provider beats it by 4+ words; then by score.
- A provider whose best method scores below 14/20 goes last in the rank; its glosses are reviewed through CSV (filter by provider). If all three score below 14/20, stop and ask the owner before phase 4.

## Verification

- `reports/gloss-spike.csv` has 20 graded rows; `gloss-spike.md` states one method per provider and a rank.
- Google quota page shows 15000/day; budget alert exists; no billing line on any provider (operator checks the billing pages).
- `grep -RIn "key" spike/gloss-spike.sh` shows only Keychain reads, no literal key.

## Risk Assessment

| Risk | L x I | Signal | Response |
|---|---|---|---|
| Google bills because the daily quota was not set | L x H | budget e-mail; quota page shows "Unlimited" | do not store the key anywhere the pipeline reads until the cap is set; phase 7 re-checks the cap |
| Account signup needs a card or is refused | M x M | provider rejects signup | continue with the remaining providers; the missing one stays `enabled = false` |
| Alignment empty for "canned" sentences | M x L | empty `alignment` in spike output | fallback in method (a) is the POS-matching candidate; counted in the score |
| A key leaks into the repo or a log | L x H | `git status` shows the spike output with headers | the script never prints request headers; outputs only translated text and counts |

## Rollback

Nothing to roll back in code. A provider account can be closed; a key is revoked in the provider console.
