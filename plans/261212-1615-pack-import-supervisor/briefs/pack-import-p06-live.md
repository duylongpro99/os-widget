# Brief: pack-import-p06-live

You are session "pack-import-p06-live". Your only job: carry out phase 6 (live acceptance and docs) of the pack import plan with /ak-cook: install the app, back up, push the migration, deploy the Worker, prove the success criteria on the live project, write the docs and the acceptance report, clean up the test pack, and mark phase 6 done. You work on main in the main checkout (docs and reports only, no product code).
The supervisor is session "Enrichment pipeline roadmap supervisor". There is no review session after you; the supervisor verifies your report.

Context
- Working dir: /Users/onedayin20902/personal/os-widget (main checkout, branch main). Timezone: Asia/Saigon. Report and docs in Vietnamese, like the existing docs.
- Read fully: plans/261202-1505-enrichment-pipeline/plan.md and phase-06-live-acceptance-and-docs.md (the steps you follow); docs/setup-guide.md §1 "Build và cài" (the only install procedure), §2 (tokens and Keychain items), §6 (migration and backup procedure); docs/architecture.md; docs/pack-import-format.md; the review reports plans/reports/code-review-261212-*.md (all five) and the cook reports for phases 3 and 4.
- State: main is at 3584b9a; phases 1–5 merged and accepted. cargo 189 passed (1 ignored), swift 519 in 46 suites, `supabase test db` 197.
- Operator decision, verbatim (2026-12-12 16:20, answer "A" to this question): "Session p06 làm hết bằng đăng nhập supabase/wrangler sẵn có trên máy và publish token như ingest đang đọc (không in giá trị), theo đúng thứ tự: cài app → backup → migration list --linked sạch → push → deploy; cuối cùng unpublish và xoá pack import-test. Supervisor hỏi lại anh một lần ngay trước khi push nếu backup hoặc migration list có gì lạ." This covers exactly those live steps and the test pack `import-test`; nothing else live.
- Supervisor decisions (binding):
  1. Hard stop before `supabase db push`: if the backup fails, or `supabase migration list --linked` shows anything other than `20261213000000` as the only local-only version (any remote-only version, any other pending one), or `supabase db push --dry-run` lists anything other than `20261213000000_pack_import.sql`, STOP, send the supervisor what you saw, and wait. Do not push.
  2. Deploy the Worker right after the push (`npx wrangler deploy` in crates/worker). Read `cpuTime` of the import requests in `wrangler tail` during C3 (the 20-item import and, once, a 2,000-item dry run built from the `items-too-many` idea but with 2,000 valid items) and record them. If any import request ends `exceededCpu`, stop the big run, record it, and tell the supervisor (it becomes an operator question: lower the item cap or a paid plan); continue the rest of the criteria with small files.
  3. Credentials: the publish token comes from Keychain service `os-widget-publish-token`, read inline as docs/setup-guide.md:109-115 shows, only inside the command that uses it, never echoed, never in a file, report or message. The server URL comes from the same section (`OS_WIDGET_SERVER`; read it the way the guide says). For the clean-up SQL, find the database connection the way docs/setup-guide.md §6 names it (`SUPABASE_DB_URL`); if it is not available from an existing Keychain item or the linked CLI (check names only, e.g. `security find-generic-password -s <service> >/dev/null`), stop and ask the supervisor; never open `.env*` files. supabase and wrangler use the logins already on this machine.
  4. App install: follow docs/setup-guide.md §1 exactly (Release build, backup of the installed app, replace, `pkill -x OSWidgetWidget`, open). If codesign shows a keychain password dialog, do not type anything; send the supervisor the pane name and wait (the operator types it).
  5. C5 (idiom card on the device): publish `import-test` and wait up to 15 minutes for the sender to pick one of its idioms. If it has not, do NOT unpublish other packs; instead send one idiom card yourself with `os-widget publish` using the body `pack_word_body` returns for an `import-test` idiom (kind `vocab`), take the screenshots, then delete that item. Screenshot popup, widget (each size you have on the desktop) and detail view with the Vietnamese setting. Also check the widget sizes there, since no committed test covers them.
  6. Do not sleep, lock or log out the Mac, do not cut the network, and use only accessibility actions or screencapture for screenshots (no synthetic keystrokes that could reach other apps). Other supervisors' sessions run on this machine.
  7. Docs (task 12) as the phase file lists, plus: a second-target file must repeat each item's source part exactly, or that item's other languages go back to pending, and the CLI prints a `warning:` line when that happens.
  8. Clean-up (task 13): unpublish and delete `import-test` (and any item you published by hand); `pack list` no longer shows it.
- Running in parallel: nothing in this plan. Other sessions share this machine. Heavy commands take turns: see Checks.

Work
1. Tasks 1–13 of phase 6 in order, with the decisions above. Before the push, send the supervisor one short SendMessage with the backup file names and the migration list / dry-run output (no secrets), then push only if decision 1 is satisfied (you do not need to wait for an answer when it is clean).
2. Write plans/261202-1505-enrichment-pipeline/reports/acceptance.md (commands, outputs, screenshots per criterion C1–C5 and C7, backup file names, migration list before the push, CPU readings, clean-up result; no token, URL with credentials, or connection string).
3. Docs: docs/architecture.md and docs/setup-guide.md as the phase lists; the grep of task 12 passes.
4. Mark phase 6 done: Status `Completed` in plan.md's Phases table, `status: completed` in phase-06's front matter with boxes ticked, the plan's Success Criteria boxes ticked for what you proved (C6 is gone), plan `status: completed` in its front matter.
5. Commit to main in small conventional commits: docs, acceptance report and screenshots, done marks. `git add` explicit paths only; the main checkout holds the operator's uncommitted files (.claude/settings.json, .gitignore, docs/design/, docs/tickets/, docs/ticket-tpl.md, docs/web-design-system.md, other plans, todo.md): never stage them. Do not push to GitHub (the supervisor pushes at the end).

Checks
- Heavy commands only through `/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/heavy-run.sh -c '<command>'`, started with `run_in_background`: the Release `xcodebuild` of the install, any cargo build/test (`-j 2`, tests `-- --test-threads=2`), `wrangler deploy` (it builds with cargo). `wrangler tail` is a long-running process: start it with `run_in_background`, track its PID, stop it when done.
- Exit 126, 75 or 73, or "operation not permitted": report to the supervisor and stop; do not work around it. Exit 124 or a hung run: check `memory_pressure`, `sysctl vm.swapusage` and `heavy-run.sh --holder`, report, do not rerun.
- After a restart or a `continue`, do not re-run a heavy command or a live step until the supervisor confirms it is safe.
- Before committing: `git diff --cached` holds no token, key or connection string (grep for `eyJ`, `sb_`, `postgres://`, `Bearer `).
- No plan, phase or decision IDs in docs text beyond the plan folder's own files and report.

Rules
- Write scope: docs/architecture.md, docs/setup-guide.md, docs/pack-import-format.md (links only), plans/261202-1505-enrichment-pipeline/** (report, screenshots, done marks), /Applications/What's up.app (install per the guide), the live Supabase project (only the push of 20261213000000 and the import-test pack rows), the live Worker (deploy of main). Do not touch product code, other plans, other packs' data, Worker secrets, Login Items beyond what the app itself does, live data beyond import-test.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
- No GitHub, no push. Stop every process you start (`wrangler tail`, `log stream`, `caffeinate`, scratch servers); `pgrep -fl "wrangler|workerd"` shows none of yours at the end.
- Secrets: read Keychain values only into a variable inside the command that uses them; never `security ... -w` alone, never echo/cat/printenv a secret, no `set -x`, no file holding a value, never open a `.env*` file. If a value is printed anyway, say in your report where and which item (never the value), so the operator can rotate it.
- Do not wait on interactive questions except where decisions 1, 3 and 4 say to wait. Send questions to the supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261212-1615-pack-import-supervisor/ or under ~/supervisor/.

When done, send "Enrichment pipeline roadmap supervisor" (SendMessage) a report of at most about 25 lines: commit SHAs (docs, report, done marks); backup file names; migration list result and push time; Worker deploy version id; per criterion C1–C5, C7 PASS/FAIL with one line of evidence each; import CPU readings (20 items, 2,000 dry run); screenshots paths; app install time and the old-app backup path; clean-up result (import-test gone, hand-published item deleted); processes stopped; anything printed that should be rotated; anything that needs the operator. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
