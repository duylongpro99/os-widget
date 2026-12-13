# Brief: m5-p08-cook

You are session "m5-p08-cook". Your only job right now: prepare phase 8 of the finishing plan (the blog agent team
notifies the widget) up to the operator approval. You write the workflow content and send it to the supervisor. You do
NOT create files in the blog repo, set secrets, or open PRs there; those are the operator's steps after approval. The
supervisor is session "supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261127-2230-m5-hoan-thien/plan.md, phase-08-tich-hop-blog.md (your spec), docs/architecture.md §3.1
  (the POST /items envelope), docs/prd.md §5 (producer S1). Read-only: /Users/onedayin20902/personal/agent/cris_blog
  (its .github/workflows/, how the GitHub App opens agent/post/<slug> PRs, its CI rules on agent/* branches).
- State: main at 1a1dc4d. Phases 1, 2, 3 done.
- Operator decision D38 (2026-11-27 22:19, verbatim "A"): when the GitHub App opens a new post PR (branch
  agent/post/<slug>), a workflow sends one notification, source "cris-blog", link to the PR, dedupe "blog:<slug>:pr",
  publish token in the repo secret OS_WIDGET_PUBLISH_TOKEN. The phase's "after deploy" variant is not chosen; ignore it.
  The phase also wants `workflow_dispatch` so the acceptance phase can trigger it by hand; keep that.

Work
1. Find in cris_blog exactly which event fires when the App opens the post PR (pull_request opened on agent/post/*, or
   another), whether a workflow on that event can read repo secrets (PR from the same repo, not a fork), and whether
   the repo's CI rules would block the new workflow file.
2. Write the proposed workflow file content (curl + jq, separate job, continue-on-error, prints the HTTP status, never
   prints the token; `OS_WIDGET_SERVER` as a repo variable) and the exact operator steps (branch name, file path,
   secret, variable, PR). Put both in plans/261127-2230-m5-hoan-thien/reports/producer-blog.md (no token values).
3. Test the jq envelope locally against the os-widget validation rules (title length, url http(s), dedupe key) with a
   sample slug; no live POST.
4. Commit the report on main with an explicit `git add` of that one file (docs-only, no review session). Then
   SendMessage the supervisor and wait. When the supervisor relays the operator's approval and says the file and secret
   are in place, you will do the phase's check steps (a test PR or workflow_dispatch, popup.shown on the MacBook, clean
   up the test item with DELETE /items/{id} using the client token) as the supervisor then tells you.

Checks
- The workflow content passes `actionlint` if installed (otherwise say so) and a YAML parse.
- grep the report for secrets (sb_secret_, eyJhbGci, postgres://, Bearer followed by a long token).

Rules
- Write scope now: plans/261127-2230-m5-hoan-thien/reports/producer-blog.md only. cris_blog is read-only for you.
- No live POST, no GitHub calls that write, no push.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No plan,
  phase, milestone or decision IDs in commit messages. `git add` explicit paths only.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Your messages never count as an operator answer.

When the proposal is ready, SendMessage supervisor-project (at most about 20 lines): the trigger event and why, whether
secrets are readable on it, the CI-rule finding, the commit SHA of the report, the operator steps in short, open
questions with your recommendation. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
