# Brief: m5-p09-check

You are session "m5-p09-check". Your only job: finish phase 9 of the finishing plan (Hermes and vocab producers) with
read-only live checks, record the results in the phase report, and mark phase 9 done on main. The supervisor is session
"supervisor-project". You do NOT push.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261127-2230-m5-hoan-thien/plan.md, phase-09-tich-hop-hermes-va-tu-vung.md (your spec, Requirements 4
  and 5, Validation), reports/producer-hermes-vocab.md.
- State: main at 7403132. Operator decision D48 (2026-11-28, file), verbatim: "A" (apply the report's proposal). On
  2026-11-28 13:1x the operator told the supervisor, verbatim: "chạy các lệnh nối giúp tôi luôn nhé", and the supervisor
  applied it:
  - backups in ~/.hermes/backups/ with suffix 261128-1310-os-widget (config, cron jobs, env file);
  - os-widget CLI in ~/.cargo/bin;
  - 2 OS_WIDGET_ variables in the Hermes env file;
  - terminal.env_passthrough in ~/.hermes/config.yaml;
  - ~/.hermes/scripts/os-widget-publish.sh (mode 700);
  - cron job 5a5dd874ca73 "os-widget-publish" every 10 min;
  - gateway restarted.
- Already observed by the supervisor:
  - Run 13:22:33 was silent (published). The app logged `popup.shown id=69b0564b-1031-48aa-96e8-2823cb87dff7 others=0
    latency_ms=1193` at 13:22:34.
  - Run 13:33:32 was silent too, with no new popup.shown.
  - The cron outputs are in ~/.hermes/cron/output/5a5dd874ca73/.

Work
1. Requirement 4: with the client token (Keychain service os-widget-client-token; read it only into a variable inside
   the curl command), `GET /items` on https://os-widget.longdaobk17.workers.dev. Confirm exactly one item with `source`
   `hermes`, and that its id matches the popup id above and its dedupe key is
   hermes:content-studio-source-digest:2026-11-23_09-02-27. Confirm the second run created nothing new. Confirm with
   /usr/bin/log (full path, with --info) that popup.shown appeared once.
2. Requirement 5: read the live `settings` (read-only) and count `vocab-cron` items in the last 24 h through `GET /items`.
   Check that the count matches the 60-minute interval. Do not change settings.
3. The Hermes item is a real notification for the operator, not a test item. Do NOT delete it; deleting live data is an
   operator decision. Say so in the report instead of "dọn mục thử".
4. Validation line on the env file: you may not read it. The supervisor already counted 2 OS_WIDGET_ lines. Write that
   in the report and do not run grep on that file.
5. Add a "Kết quả kiểm" section to reports/producer-hermes-vocab.md: the item id, the popup.shown line, the second run,
   the vocab count, and that D48 was applied by the supervisor at the operator's chat request.
6. Mark the phase 9 steps checked and the status Completed in the phase file and in plan.md. Commit on main (docs only,
   no branch, no review session).

Checks
- No token, password or env file content appears in the report, a commit, or your terminal output.
- `git show --stat` of your commit lists only the report, the phase file and plan.md.

Rules
- Write scope: those three files on main. Live: read-only GETs only. No change to ~/.hermes, the Worker or settings.
- No command may print a secret (operator rule D46):
  - Read Keychain values only into a variable inside the command that uses them.
  - Never run `security ... -w` alone, never echo or cat a secret, never use set -x.
  - Send probes of secret items to /dev/null.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on).
  `git add` explicit paths only. No plan, phase or decision IDs in commit messages. No GitHub, no push.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any plans/*-supervisor/)
  or ~/supervisor/. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 15 lines). Include:
- the hermes item id and its dedupe key;
- the popup.shown count;
- the second-run result;
- the vocab-cron count against the interval;
- the commit SHA;
- the report path.

End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
