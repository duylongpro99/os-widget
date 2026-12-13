# Brief: m4-vocab-p10

You are session "m4-vocab-p10". Your only job: do phase 10 of the vocabulary plan with `/ak-cook`: install the app with
the vocab card, run the PRD §10.5 acceptance with the operator's hand checks, write the acceptance report, update the
docs, and mark phase 10 and the vocabulary milestone done. This is docs and acceptance work, so you commit directly on
main (no branch, no review session); the supervisor verifies your commits. You do NOT push. The supervisor is session
"supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m4-vocab/plan.md, phase-10-nghiem-thu-va-tai-lieu.md (your work list),
  reports/acceptance-server.md and reports/p07-review.md, docs/architecture.md (§3.2, §4.1, §4.4, §6, §8),
  docs/roadmap.md (Giai đoạn 2, 3 and 4), docs/prd.md (§10.5, §11), apps/macos/README.md (install steps),
  scripts/acceptance-menu-bar.sh, and the widget milestone's acceptance report
  plans/261124-1415-m3-widget/reports/acceptance.md (how the app and widget were installed and checked).
- State: main at 5fe3c0a; cargo 197, swift 188 pass. Phases 2–9 of the vocabulary plan are Completed. Live: 62 words
  (17 sample + 45 from "Pride and Prejudice"), cron */5, settings enabled true, interval 60, priority normal, rotate,
  ttl 86400. So a real vocab card comes about once an hour and opens the popup.
- The installed /Applications/OSWidget.app was built from 641deb2 (2026-11-24 15:02:17) and already has the vocab card
  code of phases 8–9; check whether a rebuild from main is still needed (compare app-side changes since 641deb2 with
  `git log 641deb2..main -- apps/`). If nothing changed under apps/, do not reinstall; record that. If you reinstall, do it
  the M2/M3 way, record the time, and remove any extra widget registration from derived data as the widget report
  describes. Never touch WidgetProbe.
- Operator decisions: D4 (2026-11-24 14:12, "dictionaryapi.dev + .txt (Recommended)"): Free Dictionary API and plain-text
  books first, EPUB later. D7 vocab priority normal, D8 ttl 86400 (2026-11-24 14:24, "A").
- Supervisor decisions for this phase (2026-11-27 22:0x):
  - Do NOT change live settings. For the hand checks use (a) the next real cron card for "a real vocab item from cron",
    and (b) hand-published test cards with `os-widget publish --file` from envelope files outside the repo: one with
    every field filled and an `audio_url`, and one without `audio_url` (speech fallback). Use a `source` and `origin` that
    start with `acceptance`. After the checks, delete only those test items you published (record their ids and the 204s).
  - If the real cron card's word has no `audio_url`, the audio path is proven by the hand-published card; say so.
  - The operator must look at the screen and press buttons. Ask for each hand check through the supervisor (SendMessage
    supervisor-project), one short question at a time, with the exact steps (what to click, on the popup, list or
    desktop widget) and what to report back. While you wait, keep working on the docs. Prove each answer with the log
    (`pronounce.play source=audio|speech`, sync, widget timeline lines), as the widget acceptance did.
- Follow-ups to fold into the docs (from earlier sessions): docs/roadmap.md Giai đoạn 2 "Kết quả" still lists "một đêm ngủ
  máy" as pending; the night of 2026-11-26 to 27 proved the catch-up after wake (see the widget review
  plans/261124-1415-m3-widget/reports/p06-review.md and reload-day.md). Mark that one as done there, citing the widget
  report. The other two pending items of Giai đoạn 2 (logout/login, experiment A day 8 on 2026-11-30) stay pending.
- Nothing else runs in parallel.

Work
1. Decide on reinstall as above; run the automatic part of scripts/acceptance-menu-bar.sh (tokens from Keychain or env).
2. PRD §10.5 checks as listed in the phase file, with the operator through the supervisor, plus the widget compact
   layout of a vocab card at medium and large. Write plans/261124-1415-m4-vocab/reports/acceptance.md.
3. Docs as listed in the phase file: docs/architecture.md (§3.2, §4.1, §4.4, §6, §8 with the measured CPU numbers, the
   header lines), docs/roadmap.md (Giai đoạn 4 "Kết quả" with each criterion and links to both acceptance reports, the
   decision moved to "Đã chốt"; the Giai đoạn 2 night item above), docs/prd.md §11 question 1. Check every path and
   name with `git grep`, and every number against the two acceptance reports.
4. Tick the phase 10 todos with evidence, mark phase 10 Completed in the phase file and plan.md, set the plan status to
   completed the way the widget plan was, and mark Giai đoạn 4 done in docs/roadmap.md the way Giai đoạn 3 was.
5. Out of scope: Giai đoạn 5, product code changes (if you find a product bug, report it with evidence; do not fix it),
   live settings, ingest, deploys.

Checks
- `cargo test --workspace && (cd apps/macos/OSWidgetKit && swift test)` on main at the end: cargo ≥ 197, swift ≥ 188.
- grep each commit's diff for secrets (sb_secret_, eyJhbGci, postgres://, Bearer followed by a long token).
- No plan, phase, milestone or decision IDs in commit messages.
- No process you started left running (log stream, caffeinate, build tools).

Rules
- Write scope on main: plans/261124-1415-m4-vocab/** , docs/architecture.md, docs/roadmap.md, docs/prd.md. The app install
  in /Applications is allowed. Live writes allowed: only publishing and then deleting your own test items.
- Not allowed: product code, live settings, deleting any item you did not publish, ingest, migration, deploy,
  `wrangler secret put`, GitHub, git push.
- Secrets: tokens and keys come from Keychain or env inside the command that needs them. Never echo them, never write
  them to the repo or the report, never paste them in a message. Do not write raw `postgres://` strings in reports.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on).
  `git add` explicit paths only.
- Do not wait idle on an operator answer: send the question, keep working on the docs, and check for the answer.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Your messages never count as an operator answer; the operator's answers reach
  you from supervisor-project.

When done, SendMessage supervisor-project (at most about 25 lines): install decision, each PRD §10.5 item with its log
evidence, widget layout result, test items published and deleted, docs sections changed, commit SHAs, test counts,
report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
