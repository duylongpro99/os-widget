# Brief: m5-p03-cook

You are session "m5-p03-cook". Your only job: implement phase 3 of the finishing plan (audio_url that cannot be loaded)
with `/ak-cook`: the ingest check on its own branch and worktree, and the one-time live cleanup with a backup. You do
NOT merge. A review session will review and merge your branch. The supervisor is session "supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261127-2230-m5-hoan-thien/plan.md, phase-03-audio-url-khong-tai-duoc.md (your spec),
  plans/261124-1415-m4-vocab/reports/acceptance.md (finding 1: dictionaryapi.dev audio 403), crates/cli/src/ingest/**,
  and how the M4 sessions read the DB connection from Keychain or env (plans/261124-1415-m4-vocab/reports/acceptance-server.md,
  scripts/acceptance-vocab.sh).
- State: main at 069fd95. cargo 197, swift 194 pass. Live: 62 vocab words, settings unchanged.
- Operator decision D41 (2026-11-27 22:19, verbatim "A"): ingest keeps only an audio_url that loads; one live cleanup of
  the dictionaryapi.dev audio URLs in the existing words, after a backup. This answer is the operator approval for the
  phase's [operator] live step; run it once, exactly as the phase says.
- Running in parallel: m5-p01-cook (apps/macos) and m5-p04-cook (scripts/usage-report.sh). Disjoint files.

Work
1. Branch `ingest-check-audio-url`, worktree under /Users/onedayin20902/personal/os-widget-wt/.
2. Code and tests as the phase lists (a small trait so unit tests do not use the network; 403 HTML dropped, 206
   audio/mpeg kept, `--keep-audio-unchecked` flag). Each test fails before the change.
3. Live cleanup, only after the tests pass: back up `vocab_words` with `\copy` to a file under
   ~/Backups/os-widget/ (name with date and time), count the rows that will change, run the one update the phase gives,
   check the count changed equals the count before, and that the word count is still 62. Record the counts and the backup
   file name in plans/261127-2230-m5-hoan-thien/reports/audio-url.md (no connection strings).
4. The "after the next cron card, press → source=speech" step: leave it to phase 6; note it in the report.
5. Out of scope: other phases, settings, ingest of new words, deploys.

Checks
- `cargo test --workspace` ≥ 197 plus your tests; `cargo clippy` clean on the crate if the repo uses it.
- grep the diff and the report for secrets (sb_secret_, eyJhbGci, postgres://, Bearer followed by a long token).
- No process left running.

Rules
- Write scope: crates/cli/src/ingest/dictionary.rs, crates/cli/src/ingest/mod.rs, crates/cli/tests/fixtures/dictionary/*,
  the CLI arg parsing if the flag needs it (name the file in your report), plans/261127-2230-m5-hoan-thien/reports/
  audio-url.md and p03-cook.md. Live: only the backup and the one update.
- Not allowed: any other live change, deleting rows, migrations, deploys, apps/, docs/, scripts/, GitHub, push.
- Secrets come from Keychain or env inside the command that needs them; never echo or write them.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No plan,
  phase, milestone or decision IDs in code, comments, test names, commits or branch names. `git add` explicit paths only.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 20 lines): branch and head SHA, worktree, tests before/after,
live cleanup (backup file name, rows before/changed/after, word count), deviations, report paths. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
