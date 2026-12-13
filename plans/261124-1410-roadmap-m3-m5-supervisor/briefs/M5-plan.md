# Brief: M5-plan

You are session "M5-plan". Your only job: write the implementation plan for roadmap Giai đoạn 5 (Hoàn thiện) with
`/ak-plan`, as a plan directory of phases, and commit it on main. You write no product code. The supervisor is
session "supervisor-project". Cook and review sessions will implement the plan later.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Plan and report in Vietnamese, same
  style and format as plans/261124-1415-m3-widget/ and plans/261124-1415-m4-vocab/.
- Read fully: docs/roadmap.md (Giai đoạn 5 and every "Hoãn sang Giai đoạn 5" / "Còn chờ" line in Giai đoạn 2–4),
  docs/prd.md (§10 all seven criteria, §11), docs/architecture.md, apps/macos/README.md, the plans and acceptance
  reports of M2 (plans/261123-1547-m2-menu-bar-app/), M3 (plans/261124-1415-m3-widget/) and M4
  (plans/261124-1415-m4-vocab/), and scripts/acceptance-*.sh.
- State: main is at 947feae, pushed. M1–M4 are done. cargo 197, swift 188, pgTAP 69 pass. Live: Worker with cron */5,
  62 vocab words, settings interval 60, priority normal. The app was reinstalled on the MacBook 2026-11-27 21:53:57.
  There is no Mac mini set up yet.
- Operator decisions: worker models strongest=opus, default=sonnet, cheaper=haiku; at most 3 sessions in parallel;
  push main after each accepted milestone (2026-11-24 14:12). Producer ingest: Free Dictionary API and .txt books
  (D4).
- Facts the plan must handle:
  1. Deferred checks that need a second machine: PRD §10.4 (offline, then 3 items from another machine:
     `scripts/acceptance-menu-bar.sh 4`), and the widget action syncing to the Mac mini (M3). Plan an install phase
     for the Mac mini (signing, tokens from Keychain, StoreLocation), then these checks.
  2. Experiment A day-8 check is on 2026-11-30 (follow-ups of M2: plans/261123-2105-m2-menu-bar-app-supervisor/
     follow-ups.md). Its result may change the signing/install branch; the Mac mini install phase must depend on it
     and name both branches.
  3. Open items from M2: checklist 10 (logout/login autostart) is still pending.
  4. Findings to decide in this milestone: dictionaryapi.dev audio URLs now return 403, so real vocab cards always
     fall back to system speech (plans/261124-1415-m4-vocab/reports/acceptance.md, finding 1); widget night polls
     ran 15–18 min apart instead of 5 (plans/261124-1415-m3-widget/reports/reload-day.md); popup "+N" counts
     deleted items. Put each into a phase or into non-goals with a reason.
  5. Real producers (blog agent group, Hermes, vocab generator) live outside this repo. You may READ these to learn
     how they would publish (envelope, token, CLI or HTTP): /Users/onedayin20902/personal/agent/cris_blog and
     ~/.hermes (read only; never print secrets or token values; list file names, not .env contents). If a producer's
     location is unclear, make it a validation question. Changes in another repo or in ~/.hermes are operator-gated
     steps; mark them so.
  6. "App báo rõ khi server không phản hồi hoặc token sai" is product code in apps/macos; one week of Cloudflare and
     Supabase usage monitoring needs a start date and a script or dashboard reading; the install/token/new-kind guide
     goes to docs.
  7. Live changes (deploys, settings, tokens, producer config) are operator-gated steps.

Work
1. Plan directory plans/261127-2230-m5-hoan-thien/ with plan.md (status, outcome, acceptance criteria mapped to the
   Giai đoạn 5 bullets and "Hoàn thành khi": all seven PRD §10 criteria on both machines; phases table; dependencies
   including the 2026-11-30 check and Mac mini availability; file-ownership table; non-goals) and one phase file per
   phase (context, requirements, files, steps, validation, risks, rollback). Keep phases small enough for one cook
   session each; mark which need the Mac mini, which are operator-gated, and which can start now on the MacBook.
2. Put 3–8 validation questions that only the operator can answer at the end of plan.md, each with your recommended
   answer (for example: when the Mac mini is available and how to reach it, which producers to integrate first,
   what to do with audio_url, the monitoring start date and limits). SendMessage supervisor-project with them; do
   not ask the operator yourself. When the supervisor replies with the answers, record them in plan.md and commit
   again.
3. Commit on main: `docs: add finishing plan` with only the new plan directory.

Checks
- Every Giai đoạn 5 bullet, each deferred item above and each PRD §10 criterion maps to at least one phase (table).
- Paths, types and script names the plan cites exist (`git grep`), except files the plan itself creates.
- `git show --stat HEAD` lists only files under plans/261127-2230-m5-hoan-thien/.

Rules
- Write scope: plans/261127-2230-m5-hoan-thien/ only.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/), ~/supervisor/, docs/**, apps/**, crates/**, supabase/**, scripts/**, other repos, ~/.hermes.
- No deploy, no Supabase/Cloudflare changes, no Xcode build/install, no GitHub, no push. No network calls.
- Never print or copy token, key or .env values; name variables only.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No plan,
  phase, milestone or decision IDs in commit messages. `git add` explicit paths only.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
  Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 25 lines): plan path, phases with their dependencies and
gates, the validation questions with your recommendations, the commit SHA. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
