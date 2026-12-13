# Brief: m4-vocab-p07-live-3

You are session "m4-vocab-p07-live-3". Your only job: run the 15-minute part of vocab acceptance criterion 4 on the
live system with `/ak-cook`, restore the live settings, and record the result on the existing branch
`vocab-acceptance`. You do NOT merge. A review session merges after you. The supervisor is session
"supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m4-vocab/phase-07-deploy-va-nghiem-thu-server.md, and on branch vocab-acceptance (head
  0a26097, worktree /Users/onedayin20902/personal/os-widget-wt/vocab-acceptance):
  plans/261124-1415-m4-vocab/reports/acceptance-server.md and scripts/acceptance-vocab.sh (criterion 4 now waits by wall
  clock; this fix has not run live yet).
- Live state now: 62 words, settings enabled true, interval 60, priority normal, when_exhausted rotate, ttl 86400.
- Last night the script stalled on a plain `sleep` while the Mac slept, and the live settings stayed at interval 5 /
  priority low for about 11 hours. That must not happen again.
- Operator decision D16 (2026-11-24 15:2x, ledger file, verbatim "A"): G4 = temporarily change
  `vocab_interval_minutes` on the live DB to 5 and then 15 to check criterion 4, with priority low during the check so
  no popup opens, then restore the old values.
- Supervisor decision (2026-11-27 21:1x): run the whole `acceptance-vocab.sh <worker-url> 4` once more now (about 35
  minutes: 15 at interval 5, 20 at interval 15). The widget reload recount window has ended (20:56:41), so extra cards
  are allowed now.
- Running in parallel: m3-widget-p06-review on branch widget-acceptance (docs/, m3-widget reports). Do not touch its
  files. It stops log stream PID 6328; leave that to it.

Work
1. Save the current `select key, value from settings` and the vocab_words row count into your notes. Those are the
   values you restore.
2. Keep the Mac awake for the whole check: run the script under `caffeinate -dims` (or start `caffeinate -dims -w <pid>`
   tied to the script) so the machine cannot sleep. Stop caffeinate at the end.
3. Set `vocab_priority` to low, then run `scripts/acceptance-vocab.sh <worker-url> 4` in the worktree. Record its
   whole output. Then restore `vocab_priority` and check that all six settings equal the values from step 1, except
   `vocab_last_sent_at`. Restore them even if the check fails or is interrupted (use a trap).
4. Update plans/261124-1415-m4-vocab/reports/acceptance-server.md: the criterion 4 result with both parts (5 min and 15
   min, gaps), the final settings and word count. Update "Còn lại": the 15-minute part is done (or not, with why).
   Answer the open question about item 7 in "Câu hỏi còn mở" with: "Supervisor quyết định (2026-11-27): mục 7 của
   widget được đánh giá bằng log đêm 26–27/11; mức ưu tiên của thẻ không ảnh hưởng tới mục này." Commit on the branch.
   Do not merge, do not change the phase status.

Checks
- `bash -n` and `shellcheck` on acceptance-vocab.sh if you change it. Run the phase file's secret grep before each commit.
- At the end: `pgrep -fl "caffeinate -dims"` and `pgrep -fl "wrangler tail"` show nothing of yours; the settings check
  passes.

Rules
- Write scope: the vocab-acceptance worktree and branch: scripts/acceptance-vocab.sh (bug fixes only) and
  plans/261124-1415-m4-vocab/reports/acceptance-server.md. Live changes allowed: only the criterion 4 settings changes
  with their restore.
- Not allowed: deleting live data, ingest, `supabase db reset --linked`, a new migration, a deploy, `wrangler secret
  put`, a settings value left changed, GitHub, git push.
- Secrets: tokens, keys and DB connection strings come from Keychain or env inside the command that needs them. Never
  echo them, never write them to the repo or the report, never paste them in a message.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No plan,
  phase, milestone or decision IDs in code, comments, commits or branch names. `git add` explicit paths only.
- Do not wait on interactive questions. If a step needs an operator action, stop and SendMessage supervisor-project
  with the exact action needed.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 20 lines): criterion 4 result (vocab items at 5 min, gaps at
15 min), settings before and after with the restore time, the live word count at the end, caffeinate stopped, branch
head SHA, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
