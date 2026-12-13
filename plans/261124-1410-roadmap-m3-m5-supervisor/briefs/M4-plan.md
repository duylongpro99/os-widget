# Brief: M4-plan

You are session "M4-plan". Your only job: write the implementation plan for roadmap Giai đoạn 4 (vocabulary) with
`/ak-plan`, as a plan directory of phases, and commit it on main. You write no product code. The supervisor is
session "supervisor-project". Cook and review sessions will implement the plan later.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Plan and report in Vietnamese
  (same style and format as plans/261123-0159-m1-server/ and plans/261123-1547-m2-menu-bar-app/).
- Read fully: docs/roadmap.md (Giai đoạn 4 scope and "Hoàn thành khi" 1–5), docs/prd.md (FR-15, FR-24..FR-27, §10
  item 5, §11), docs/architecture.md (§3.2 vocab body, §4.1–4.4, §6 "Phát âm", §8 Cron Trigger limits and the
  16–21 ms cold-isolate CPU, §9), plans/261123-0159-m1-server/ (plan, phases, reports/acceptance.md),
  plans/261123-1547-m2-menu-bar-app/plan.md. Code: crates/envelope, crates/worker, crates/cli, supabase/**,
  scripts/acceptance-server.sh, apps/macos/OSWidgetKit/** (card views, fallback view for unknown kinds).
- State: main is at 2f7bf2e (M2 closed). `cargo test --workspace` 92 passed; `swift test` 127 passed. Worker is
  deployed and passed M1 acceptance; the app shows vocab items only with the fallback view today.
- Operator decision D4 (2026-11-24 14:12, verbatim): "dictionaryapi.dev + .txt (Recommended)". Meaning: ingest uses
  the Free Dictionary API (https://api.dictionaryapi.dev, free, no key) and plain-text (.txt) books first; EPUB is
  out of scope for now. The plan must include a first step that checks field coverage of the API on 20 sample
  words (ipa, pos, definitions, examples, synonyms, antonyms, audio) before any ingest code; you may run those 20
  read-only GET requests yourself while planning and record the numbers in the plan.
- Other operator decisions (2026-11-24 14:12): worker models strongest=opus, default=sonnet, cheaper=haiku; at most
  3 sessions in parallel; push main to origin after each accepted milestone.
- Facts the plan must handle:
  1. Cron Trigger on the free plan: 10 ms CPU per run, and a cold Rust isolate already costs 16–21 ms. Plan how
     the cron stays cheap (e.g. one PostgREST RPC that picks and marks a word and inserts the item in one SQL
     call), and how to measure it after deploy.
  2. Interval and exhaustion behaviour live in the `settings` table and must take effect without redeploy
     (criteria 4, 5). Context sentences from a book (criterion 3) and words that cannot be completed by the API
     are not ingested.
  3. Deploying the Worker, running migrations on the live Supabase project and adding a Cron Trigger are live
     changes: mark them as operator-gated steps in the plan (the supervisor asks the operator before a cook runs
     them).
  4. Client part (full vocab view in popup and list, pronunciation with AVSpeechSynthesizer or audio_url, compact
     widget layout) touches apps/macos/OSWidgetKit. Session "M3-plan" is planning the widget in parallel
     (plans/261124-1415-m3-widget/). Put the widget compact vocab layout in its own phase that depends on M3's
     widget phases, and keep server phases independent of apps/ so they can run alongside M3's cooks.

Work
1. Plan directory plans/261124-1415-m4-vocab/ with plan.md (status, outcome, acceptance criteria mapped to roadmap
   "Hoàn thành khi" 1–5 and PRD §10 item 5, phases table, dependencies including the one on M3, file-ownership
   table, non-goals: EPUB, other dictionary APIs) and one phase file per phase (context, requirements, files, steps,
   validation, risks, rollback). Keep phases small enough for one cook session each; mark which are server-only.
2. Put 3–8 validation questions that only the operator can answer at the end of plan.md, each with your recommended
   answer (for example: default exhaustion behaviour stop vs rotate, which book to ingest first, priority of vocab
   items). SendMessage supervisor-project with them; do not ask the operator yourself. When the supervisor replies
   with the answers, record them in plan.md and commit again.
3. Commit on main: `docs: add vocabulary plan` with only the new plan directory.

Checks
- Every Giai đoạn 4 bullet and "Hoàn thành khi" item maps to at least one phase (table in plan.md).
- Paths, types and API names the plan cites exist (`git grep`), except files the plan itself creates.
- `git show --stat HEAD` lists only files under plans/261124-1415-m4-vocab/.

Rules
- Write scope: plans/261124-1415-m4-vocab/ only.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/), ~/supervisor/, docs/**, apps/**, crates/**, supabase/**, spikes/**.
- No deploy, no Supabase/Cloudflare changes, no Xcode build/install, no GitHub. The only network use allowed is the
  20 read-only GET requests to api.dictionaryapi.dev.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  No plan, phase, milestone or decision IDs in commit messages. `git add` explicit paths only. main may move
  (M3-plan commits too): commit on top, local only, no push.
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation and keep working.
  Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 25 lines): commit SHA, phase list with one line each
(server-only or client, and dependencies on M3), the API coverage numbers on the 20 words, the operator-gated live
steps, the validation questions with your recommendations, plan path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
