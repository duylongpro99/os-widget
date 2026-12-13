---
title: "Plan the What's up redesign"
date: 2026-11-30
summary: "Turned the approved What's up demos into a 9-phase implementation plan with validated behaviour decisions"
---

# Plan the What's up redesign

## What happened
OS Widget is being rebranded to "What's up". Design went through several HTML demo rounds in plans/reports/design-261130-*.html. The user rejected coral and vivid palettes (too close to Claude Code, too loud) and approved five soft gradient palettes, the Peek menu bar icon and Aurora widgets.

## Decision
Plan at plans/261130-1152-whats-up-redesign: shared theme module with a day-seeded palette schedule (05/09/13/17/20 slots), rebrand of display names only (bundle ids, Keychain and App Group kept), Peek template icon with per-state animation, greeting popup, list with the newest item always expanded and capped, detail window, Aurora items and vocab widgets, whatsup:// deep links. Validation: expanding a row marks it read, the greeting opener rotates, the vocab widget has small and medium sizes, idle Peek blinks every 2 to 3 minutes.

## Next steps
Implement with /ak-cook on the plan; phases 1 and 2 can start first.

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.
