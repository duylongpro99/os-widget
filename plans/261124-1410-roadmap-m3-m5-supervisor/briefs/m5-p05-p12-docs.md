# Brief: m5-p05-p12-docs

You are session "m5-p05-p12-docs". Your job: (1) close phase 5 of the finishing plan in its records, then (2) do phase 12
(setup guide and doc updates). Docs only, on main, two commits. The supervisor is session "supervisor-project". You do
NOT push.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese. Docs are written in
  Vietnamese with full sentences, like the existing files in docs/.
- Read fully: plans/261127-2230-m5-hoan-thien/plan.md, phase-05-kiem-a-ngay-8-va-chon-nhanh.md, phase-12-huong-dan.md
  (your spec for part 2), reports/a-day-8.md, reports/macbook-install.md (phase 6), reports/producer-blog.md,
  the phase 9 report(s) under reports/, reports/p01-review.md and p07-review.md, apps/macos/README.md, docs/architecture.md,
  docs/roadmap.md.
- State: main at 0d89e92. Phases 1, 2, 3, 6, 7, 8, 9 Completed. Phase 5: day-8 check done (f443b5e, branch "A đạt": install
  per apps/macos/README.md, no periodic rebuild); only checklist 10 (logout/login) is open.
- Operator decision on checklist 10 (verbatim, chat 2026-11-30 13:23): "cứ approve lần kiểm này quà cho qua". The operator
  accepted checklist 10 without a real logout. An earlier "A2 done" at 13:02 was not a logout (OSWidget kept PID 63177
  started 10:35:53; loginwindow running since 2026-11-22). Launch at login is still covered only by earlier evidence:
  find it (M2 reports, App/LaunchAtLogin.swift, category `login`) and cite it.

Work
Part 1, phase 5 close:
1. In reports/a-day-8.md and the phase 5 file, record checklist 10 as "không kiểm trên máy thật; operator chấp nhận" with the
   quote, the time, the 13:02 fact above, and the earlier evidence you cite. Do not write it as PASS.
2. Mark the checklist 10 step checked with that note, phase 5 status Completed in its frontmatter and in plan.md row 5.
3. Commit (docs only): those files plus plan.md.
Part 2, phase 12, exactly as phase-12-huong-dan.md says (Requirements 1-4, Steps, Validation):
4. Write docs/setup-guide.md from the real reports, not memory. Install section follows branch "A đạt" (no periodic
   rebuild). Error section uses the phase 1 status table and the phase 7 numbers (5 failed rounds → open; pause 30 s doubling,
   at most 15 min, jitter ±20%; 401/403 stop until config changes; 20-request burst then 1 per 6 s) and the real sequence seen
   in macbook-install.md. Name Keychain items and environment variables, never values.
5. Update apps/macos/README.md (pointer, no duplication), docs/architecture.md §3.3, §6, §9 (§9: say no periodic rebuild,
   branch "A đạt"), docs/roadmap.md Giai đoạn 2, 3, 5 as Requirement 4 says (D37, 2026-11-27).
6. Run every Validation check of phase 12 (relative links open, paths exist via git grep/ls, the secret grep is empty,
   setup-guide.md under 800 lines). Mark the phase 12 steps and status Completed in its file and plan.md row 12.
7. Commit (docs only).

Checks
- `git show --stat` of commit 1 lists only a-day-8.md, the phase 5 file, plan.md (and a-c-results.md if you touched it).
- `git show --stat` of commit 2 lists only docs/setup-guide.md, apps/macos/README.md, docs/architecture.md,
  docs/roadmap.md, the phase 12 file and plan.md.
- No token, URL secret or Keychain value anywhere.

Rules
- Write scope: the files listed in Checks, on main. Do not touch apps/** sources, crates/**, the Worker, Supabase,
  ~/.hermes, the blog repo, docs/prd.md (phase 13 owns its status), or phases 11 and 13 files.
- No command may print a secret (operator rule D46):
  - Read Keychain values only into a variable inside the command that uses them (you should not need any).
  - Never run `security ... -w` alone, never echo or cat a secret, never use set -x.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on).
  `git add` explicit paths only (`todo.md` at the repo root is the operator's; never add it). No plan, phase or decision IDs
  in commit messages. No push.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any plans/*-supervisor/)
  or ~/supervisor/. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 15 lines): the two commit SHAs with their file lists, the
checklist 10 wording and the earlier evidence you cited, the Validation results of phase 12, setup-guide.md line count.
End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
