# Brief: whats-up-redesign-p09-docs

You are session "whats-up-redesign-p09-docs". Your only job: with /ak-cook, bring the docs in line with the merged What's up redesign (phase 9 step 4), committing straight to main. You change no product code or scripts. The supervisor is session "whats-up-redesign-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Docs language: follow each file's existing language.
- Read fully: plans/261130-1152-whats-up-redesign/plan.md (Decisions, Validation Log), phase-09-verification-and-docs.md, all phase files 1–8 and their review reports under plans/261130-1152-whats-up-redesign/reports/, then docs/prd.md, docs/architecture.md, docs/setup-guide.md, apps/macos/README.md (and docs/roadmap.md only if it describes the macOS UI).
- State: main is at 040a1ef with phases 1–8 and the final fixes merged (docs/setup-guide.md section 1 already has the widget-extension `pkill` step; keep it).
- Running in parallel: whats-up-redesign-p09-selfcheck is reinstalling the app and verifying on this Mac; it only commits its own report under plans/261130-1152-whats-up-redesign/reports/. Do not touch the installed app or that report.

Work
1. Update, in the smallest owning places and without copying machine-owned details:
   - the user-visible name "What's up" (bundle ids, module, project and product names stay; say so where an engineer would be confused, e.g. Login Items or the app file still read OSWidget);
   - the theme module and palette schedule (five palettes, slots 05–09, 09–13, 13–17, 17–20, 20–05, daily seeded shuffle, light/dark, widget timeline entries at slot changes);
   - the Peek menu bar icon and its six states, one animation per change, idle blink every 2–3 min, nothing under Reduce Motion (PRD FR-5);
   - the list: newest item expanded with a 320 pt cap and "Xem tiếp trong cửa sổ lớn", other items expand in place, and the read rule from the Validation Log replacing FR-10a's click rule (expanding a collapsed row, opening its link, opening it in the window, or a widget tap on a collapsed item marks read; the default-expanded newest item stays unread) (PRD FR-9, FR-10a);
   - the detail window (entry points, previous/next, ↑/↓, Esc, frame remembered);
   - the popup greeting (rotating opener, line per kind, countdown bar) where the PRD describes the popup;
   - widgets: Aurora items widget sizes, the new vocab widget (small, medium), dimmed/accented behaviour, timelines (PRD FR-13);
   - deep links `whatsup://item/<id>`.
2. Keep each doc within its existing structure; docs/ files stay under 800 lines each.
3. Do not mark phase 9 done yet. When your docs commit is on main, report and wait: the supervisor will tell you when the self-check passed, and then you set phase 9's row in plans/261130-1152-whats-up-redesign/plan.md to "Done", `status: done` in phase-09-verification-and-docs.md (untracked on main; commit it), the plan's frontmatter `status: done` and tick the Success Criteria the reports prove, in one commit.
4. Out of scope: product code, scripts, reports of other sessions.

Checks
- Every claim you add matches the code on main (cite the file you checked in your report).
- Links in the changed docs resolve (`grep -o '](\.[^)]*)'` and check the paths exist).
- `wc -l docs/*.md` stays ≤ 800 per file.
- Commit messages contain no plan, phase or decision IDs.

Rules
- Write scope: docs/prd.md, docs/architecture.md, docs/setup-guide.md (outside section 1's install block unless a fact is wrong), apps/macos/README.md, docs/roadmap.md only if needed; later, plan.md and phase-09-verification-and-docs.md for the done mark. Do not touch product code, scripts, other plan or report files, /Applications/OSWidget.app.
- Conventional commits ending with: `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only. Do not commit the operator's other untracked files.
- No GitHub, no push.
- Never print a secret.
- Do not ask the operator anything. Send questions to whats-up-redesign-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.

When the docs commit is on main, send whats-up-redesign-supervisor (SendMessage) a report of at most about 20 lines: the commit SHA(s), the files changed with one line each on what changed, the PRD requirements updated, line counts, and that you are waiting for the go to mark phase 9 done. After the go, send a second short message with the done-mark commit SHA. End each message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
