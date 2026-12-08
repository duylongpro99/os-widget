# Acceptance: language pack schema on live

Date: 2026-12-07. Project `gykrhmpliphrcpiryzuq`, Worker `os-widget`. Branch `feat/language-pack-schema`,
rebased onto `main` (`b4ae27e`) before the push.

Result: the migration `20261203000000_language_packs.sql` is live, every word and context came across, vocab
sending works unchanged, and all four acceptance criteria pass.

## Steps

| Step | Result |
|---|---|
| 1. Backup | `~/backups/os-widget/before-language-packs-schema.sql` (full schema) and `before-language-packs-data.sql` (data, includes `vocab_words`), mode 600, outside the repo |
| 2. Counts before | `vocab_words`: 62 words, 46 with a non-blank `context`, 10 sent |
| 3. Gate and push | `supabase migration list --linked`: no remote-only versions; `db push --dry-run` listed only `20261203000000_language_packs.sql`; `db push` applied it |
| 4. Check | pack `english` is `published` with `target_langs {vi}`; `pack_words`: 62 words, 46 contexts, 10 sent (equal to step 2); `vocab_words` no longer exists; `anon` and `authenticated` cannot select from the three pack tables |
| 5. Worker and acceptance | `wrangler deploy`, version `a37dd1c0-4d4a-4e26-b1fc-b9293bd5b569`; `scripts/acceptance-vocab.sh` criteria 2, 3, 4, 5: all PASS (output below) |
| 6. Tick | `wrangler tail` showed `vocab.tick status=sent`; the first due tick after the push sent `minds` at 10:40:31 UTC from `pack_words`; `settings.vocab_last_sent_at` advanced with it. Cards sent after the push have the same `source` (`vocab-cron`), priority, body keys and 1-day TTL as cards sent before |
| 6a. Usage report | database figures present: `db_bytes=13137587`, `pack_words=62`, `pack_word_translations=0`; no `na` |

## Acceptance script output

```
PASS 2 ingest words: first run 'stored 3, skipped 1', second run 'stored 3, skipped 1'; rows 62 before the second run, 62 after; 3 of the four words stored
PASS 3 ingest book: 'stored 1, skipped 2'; 1 words with origin acceptance-book, each with a sentence from the book (wandered)
PASS 4 interval change without deploy: interval 5: 3 vocab items in 15 min; interval 15: 1 in 20 min, gaps 900s
PASS 5 when words run out: local pgTAP: Files=2, Tests=120, Result: PASS; live vocab_when_exhausted 'rotate' (want 'rotate'); vocab-cron items without a word or meanings: 0
checks failed: 0
removed: 0 test words from the English pack
```

`vocab_interval_minutes` was restored to 60 and confirmed after the run.

## Notes

- The usage report verdict for 2026-12-06 is `WARN` because fetch CPU p99 was 41.6 ms against the 10 ms
  warning threshold. That day predates this migration; `exceeded_cpu=0`.
- Four words with an `acceptance*` origin were already in `vocab_words` from earlier vocab acceptance runs and
  moved into the English pack. The script removes only words it creates. On 2026-12-08, at the owner's
  request, they were backed up to `~/backups/os-widget/acceptance-words-20261208.csv` and deleted
  (garrulous, meticulous, serendipity, wandered); the pack now holds 58 words, none with an `acceptance*`
  origin.
- The owner confirmed on 2026-12-08 that the card looks the same in the installed app as before.
