# Brief: m5-p03-review

You are session "m5-p03-review". Your only job: review branch `ingest-check-audio-url` (phase 3 of the finishing plan:
ingest keeps only an audio_url that loads, plus the one live cleanup already done) with `/ak-code-review`, fix small
findings on the branch, mark phase 3 done and merge it into main. The supervisor is session "supervisor-project". You do
NOT push.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261127-2230-m5-hoan-thien/plan.md, phase-03-audio-url-khong-tai-duoc.md, and on the branch (head
  c3846cb, worktree /Users/onedayin20902/personal/os-widget-wt/ingest-check-audio-url) the reports
  plans/261127-2230-m5-hoan-thien/reports/p03-cook.md and audio-url.md and the diff against main (crates/cli/src/ingest/
  dictionary.rs, mod.rs, crates/cli/src/main.rs).
- State: main at 069fd95 (cargo 197). The branch reports cargo 206; the supervisor reran it in the worktree: 206 passed.
- Live cleanup already done by the cook under operator decision D41 "A": backup ~/Backups/os-widget/vocab_words-20261127-223451.csv
  (62 rows, 54 dictionaryapi.dev URLs), 54 rows changed, 62 words left. Do not change live data again.
- Supervisor decisions on the cook's deviations:
  1. The update wrapped in a CTE to count rows, same condition: accepted.
  2. The failed first run (syntax error in the check block, not committed): accepted; confirm with a read-only count
     that the live table now has 62 words and 0 audio_url values with `dictionaryapi.dev` (read the DB connection the
     way scripts/acceptance-vocab.sh does; never print it).
  3. `acceptance-vocab.sh 2` not rerun because it writes live: accepted; not needed for this phase.
  4. The cron card press with source=speech: left to phase 6, accepted.
  5. 8 rows with audio_url JSON null: check the app and Worker treat JSON null the same as a missing key (read the
     code). If not, report it; do not change live data.
- Running in parallel: m5-p01-cook (apps/macos) and m5-p04-cook (scripts/, idle). Disjoint files. If main moved when
  you merge, merge again on the new main.

Work
1. Review the diff: correctness against the phase requirements, the trait keeps unit tests off the network, the real
   probe has a timeout and does not download the whole file, the flag works for both commands, tests are real. Run a
   quick mutation of your own and show at least one new test fails.
2. Fix small findings on the branch, each its own commit with a test where testable.
3. Mark phase 3 Completed in the phase file and in plan.md (status column), as phase 2 was marked. Write
   plans/261127-2230-m5-hoan-thien/reports/p03-review.md. Commit on the branch.
4. On main: `git merge --no-ff ingest-check-audio-url`, run `cargo test --workspace` and `cargo clippy --workspace -- -D
   warnings`, then remove the worktree and delete the branch.
5. Out of scope: other phases, live writes, apps/, docs/, scripts/.

Checks
- `cargo test --workspace` on main after the merge ≥ 206. No process left running.
- No plan, phase, milestone or decision IDs in code, comments, test names or commit messages.
- grep the merge diff for secrets (sb_secret_, eyJhbGci, postgres:// with a password, Bearer followed by a long token).

Rules
- Write scope: the branch's files (the three code files, the two reports, plan.md and the phase file status, your review
  report), then the merge commit on main. Live: read-only queries only.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on).
  `git add` explicit paths only. No GitHub, no push.
- Secrets come from Keychain or env inside the command that needs them; never echo or write them.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 20 lines): findings and fix SHAs, the mutation check, the
live read-only counts, the JSON null answer, the phase-status commit SHA, the merge SHA, test counts after the merge,
worktree/branch removed, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
