# Brief: M3-plan

You are session "M3-plan". Your only job: write the implementation plan for roadmap Giai đoạn 3 (widget) with
`/ak-plan`, as a plan directory of phases, and commit it on main. You write no product code. The supervisor is
session "supervisor-project". Cook and review sessions will implement the plan later.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Plan and report in Vietnamese
  (same style and format as plans/261123-1547-m2-menu-bar-app/).
- Read fully: docs/roadmap.md (Giai đoạn 3 scope, "Hoàn thành khi", and the "Ghi chú cho Giai đoạn 3" paragraph at
  the end of Giai đoạn 2), docs/prd.md (FR-11..FR-13, FR-18..FR-20, NFR-2, §10 item 2), docs/architecture.md (§6,
  especially "App thanh menu đã làm" and "Chia sẻ dữ liệu giữa app và widget"; §9),
  plans/261122-0754-m0-kiem-chung-worker-rust/reports/b-results.md (widget reload latency and throttling),
  plans/261122-0754-m0-kiem-chung-worker-rust/reports/a-c-results.md, plans/261123-1547-m2-menu-bar-app/plan.md and
  its phase files and reports/acceptance.md, plans/261123-2105-m2-menu-bar-app-supervisor/follow-ups.md.
  Code: apps/macos/project.yml, apps/macos/App/**, apps/macos/OSWidgetKit/** (store, card views, sync engine),
  spikes/widget-probe/ (read only: how the probe widget extension, App Group and reload were set up).
- State: main is at 2f7bf2e (M2 closed). `cargo test --workspace` 92 passed; `swift test` in
  apps/macos/OSWidgetKit 127 tests passed. The OSWidget app is installed on the MacBook and runs.
- Facts the plan must handle:
  1. Today only the app writes store.json. Widget buttons (read, delete via AppIntent) must also change the store
     and the action queue, so the plan needs a cross-process write design (file coordination/locking, or the
     widget writes an intent file the app drains, or the widget AppIntent runs in the app process). Pick one, with
     the reason, and a test.
  2. B measured reload p50 66 ms, throttled when called back to back; NFR-2 says coalesce to at most one reload per
     5 s, reload only when widget content changes. The background reload budget is not measured yet: the plan
     must include a way to count reloads over a day of real use (roadmap "Hoàn thành khi" needs it).
  3. Experiment A's day-8 check is on 2026-11-30 and may change signing or the store location (App Group vs
     Application Support, see the M2 plan table "Nhánh theo kết quả thử nghiệm"). Mark which phases depend on it and
     write the fallback branch. Coding does not wait for 2026-11-30 (operator decision for M2, 2026-11-23 22:35:
     "chúng ta không thể chời tới ngày 30/11 để tiếp tục, để note lại đó đến ngày sẽ kiểm tra lại, cứ move on").
  4. The "action syncs to the other machine" criterion needs a second machine; the operator has only the MacBook now.
     Plan it the M2 way: verify on one machine through the API with the client token, real second-machine check in
     Giai đoạn 5.
  5. Vocab compact layout in the widget belongs to Giai đoạn 4 (session M4-plan plans it in parallel). M3 must keep
     the widget layout open for a per-kind compact view (fallback title + summary for kinds without one).
- Operator decisions for this supervision (2026-11-24 14:12): worker models strongest=opus, default=sonnet,
  cheaper=haiku; at most 3 sessions in parallel; push main to origin after each accepted milestone.
- Running in parallel: session "M4-plan" writes plans/261124-1415-m4-vocab/ only. Do not touch it.

Work
1. Plan directory plans/261124-1415-m3-widget/ with plan.md (status, outcome, acceptance criteria mapped to the
   roadmap "Hoàn thành khi" and PRD §10 item 2, phases table, dependencies, file-ownership table so phases can run
   in parallel where safe, non-goals) and one phase file per phase (context, requirements, files, steps,
   validation, risks, rollback). Keep phases small enough for one cook session each.
2. Cover: widget extension target in project.yml (medium and large sizes), reading the shared store, newest first,
   per-kind compact layout with fallback, read/delete AppIntents and the cross-process write design, app reload
   policy (only on content change, coalesced ≥ 5 s, logged so it can be counted), tests, and how acceptance is
   checked (a script in the style of scripts/acceptance-menu-bar.sh plus a short manual checklist for what only the
   operator can see on the desktop).
3. Put 3–8 validation questions that only the operator can answer at the end of plan.md, each with your recommended
   answer. SendMessage supervisor-project with them; do not ask the operator yourself. When the supervisor replies
   with the operator's answers, record them in plan.md and commit again.
4. Commit on main: `docs: add widget plan` with only the new plan directory.

Checks
- Every Giai đoạn 3 bullet and "Hoàn thành khi" clause maps to at least one phase (table in plan.md).
- Paths, types and API names the plan cites exist (`git grep`), except files the plan itself creates.
- `git show --stat HEAD` lists only files under plans/261124-1415-m3-widget/.

Rules
- Write scope: plans/261124-1415-m3-widget/ only.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/), ~/supervisor/, docs/**, apps/**, spikes/**, crates/**, supabase/**.
- No Cloudflare, Supabase, Xcode build/install or GitHub actions; never touch the installed WidgetProbe or OSWidget
  apps.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  No plan, phase, milestone or decision IDs in commit messages. `git add` explicit paths only. main may move
  (M4-plan commits too): commit on top, local only, no push.
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation and keep working.
  Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 25 lines): commit SHA, phase list with one line each,
which phases depend on the A day-8 result, the cross-process write choice, the validation questions with your
recommendations, plan path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
