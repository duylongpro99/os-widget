---
handoff-version: 1
created: 2026-12-08 21:06 Asia/Saigon
from-session: os-widget-12
to-session: project-advisor
language: Vietnamese (the user writes in Vietnamese; reply in Vietnamese)
---

# Handoff: Claude certification mock-exam app — `/ak-advise` interview in progress

## Mission and current status

**Task focus (verbatim):** "sang session project-advisor để tiếp tục, vì đây là project os-widget trong khi chúng ta đang discuss project mới"

**Desired outcome:** Finish the `/ak-advise` workflow for a NEW project, which is unrelated to `os-widget`. The user is studying for the Claude certifications and wants an app that automatically gathers source material and generates realistic mock exams. Searching for questions online by hand takes too long.

**Original request (verbatim):** "Hiện tôi đang học các chứng chỉ của claude code, tôi muốn được vài lần đề thì thử, nhưng lên mạng tìm câu hỏi khá tốn thời gian, tôi muốn có một app tự động tìm kiếm và tạo đề thi thử sát với thực tế"

**Done so far:**
- Steps 1–2 of ak-advise are done. The input was analyzed. No codebase scout was run because the project does not exist yet.
- Step 3, the interview, is mostly done: six questions were answered (see Decisions).

**Remaining:**
- Step 3: one or two more questions, if needed (see Open risks).
- Step 4: reframe, render a preview, and get the user's explicit confirmation.
- Step 5: deliver the advice in all nine sections, including the handoff brief.
- Step 6: no output flags were passed, so the advice goes in the conversation only.

## Scope and guardrails

- The work is advisory only. Do not write code. The only files to write are advise reports and previews.
- Do not touch the `os-widget` repository. This project is new and does not belong there. Ask the user where the new project's workspace and plans should live before writing any report or preview file there.
- Ask exactly ONE question per AskUserQuestion call.
- Never recommend exam dumps (leaked real exam questions). Using them breaks the Pearson/Anthropic exam agreement and can cost the user the certificate.
- Do not override the user's decisions. Record any disagreement as a trade-off.
- The user's memory says to make design demos as local HTML files, never as Artifacts.

## Current state

- Workspace observed: `/Users/onedayin20902/personal/os-widget`, branch `main`, HEAD `63144db`. This is irrelevant to the new project.
- The new project has no repository, files, or plan yet.
- The only file this session created is this handoff.

## Decisions and rationale

Interview answers from the user:

| # | Question | Answer |
|---|----------|--------|
| 1 | Which certifications? | Several: Claude Certified Associate – Foundations, Developer – Foundations, Architect – Foundations, Architect – Professional |
| 2 | Why build an app instead of buying a practice set (Tutorials Dojo, Whizlabs, Educative, Udemy)? | **Always fresh questions** and **saving money** |
| 3 | What form should the app take? | **A standalone web app.** The user chose this over the recommended Claude Code skill that would output HTML. |
| 4 | Where should content come from? | The user asked the advisor to propose a solution. The advisor proposed: the official exam guides and Anthropic/Claude Code docs as the main source, refreshed on a schedule; questions generated per domain and weight, each with a source link; public sample questions used only to learn the question style; no dumps and no scraped question banks. The user has **not** confirmed this yet; confirm it in the reframing. |
| 5 | Who uses it and where does it run? | **Only the user, online.** Deployed so they can study on phone and computer, with simple protection. |
| 6 | Claude API budget? | **As cheap as possible.** The advisor's resulting direction: generate the question bank with Claude Code on the user's existing subscription, then push it to the web app instead of calling a paid API at runtime. |
| 7 | What should the app do after an exam is submitted? (multi-select) | All four: **score per domain** (scale of 1000, pass mark 720), **explanation and source** for every option, **review wrong answers / weak domains**, **history synced across devices**. The last one needs a small backend or storage. |

Architecture implied so far, not yet confirmed: question bank generated locally with Claude Code, then a web app deployed online behind single-user protection, plus small storage to sync history.

## Work performed

- Two WebSearch queries about the certification lineup and exam format. Findings:
  - There are four proctored exams through Pearson VUE: CCAO-F, CCDV-F, CCAR-F, CCAR-P. Reported prices are about $99, $125, $125, and $175.
  - Several sources say that **only organizations in the Claude Partner Network** can register. This is unverified for the user's case.
  - Pearson's page says the content of the Associate, Developer Foundations, and Architect Professional exams is **updated from 2026-12-07**. Older online questions are probably stale.
  - Architect Foundations, according to third-party sources: about 60 single-answer multiple-choice questions, 120 minutes, pass at 720/1000, scenario-based, 5 weighted domains. Domain names and weights must come from Anthropic's official exam guide, which was not retrieved.
- No code, no files except this one.

## Verification

- Not run: retrieving the official exam guides (domains and weights) for all four exams.
- Not run: checking whether the user's organization is a Claude Partner Network member, which decides whether the user can sit the exams at all.
- Not run: cost estimate. The figure of $0.5–2 per 60-question exam was a rough guess given to the user, labelled unverified.

## Open risks and blockers

- **Eligibility:** if the exams are partner-only, confirm the user can actually register. This does not block the app, but it affects the motivation.
- **Remaining interview gaps:**
  - Question and explanation language: English like the real exam, or Vietnamese explanations?
  - Whether the user can provide a preferred hosting or stack, for example Cloudflare Pages + D1/KV.
  - How "realistic" is measured. Proposed measure: format, timer, and domain weights match the official guide; every answer key is backed by a cited doc passage.
- **Quality risk:** generated questions can have wrong answer keys. The advice should include a verification pass, such as a second model checking each answer against its cited source.
- The user's choice of a web app over the cheaper skill/HTML route adds hosting and maintenance cost. Record this as a trade-off; do not reverse it.

## Exact next actions

1. **First safe step:** Read this file, greet the user in Vietnamese, and ask ONE question to confirm the content-source proposal (Decision #4), or ask the most important remaining gap.
2. Fetch the official exam guides for the four certifications (domains, weights, format), using the Pearson VUE page and Anthropic's pages as the starting point.
3. Ask where the new project lives, so that reports and previews are written there and not in os-widget.
4. Write the reframing (problem, requirements, goals, Done means, non-goals, constraints). Render a preview of the hypothetical end state: the exam screen, the result screen with per-domain scores, and the data flow from docs through Claude Code generation to the question bank and the web app. Get explicit confirmation.
5. Deliver the full ak-advise advice, including the work checklist, success metrics, and handoff brief.

## Source pointers

- Skill: `/Users/onedayin20902/personal/os-widget/.claude/skills/ak-advise/SKILL.md`. It may also be installed globally for the successor session.
- [Four role-based Claude certifications (Claude blog)](https://claude.com/blog/four-role-based-claude-certifications)
- [Pearson VUE — Claude Certification Program](https://www.pearsonvue.com/us/en/anthropic.html)
- [Partner certifications FAQ](https://anthropic-partners.skilljar.com/page/faq-certifications)
- Third-party format notes, unverified: [Tutorials Dojo CCAR-F guide](https://tutorialsdojo.com/ccar-f-claude-certified-architect-foundations-study-guide/), [Whizlabs CCA-F guide](https://www.whizlabs.com/blog/cca-f-exam-guide/)
