---
phase: 7
title: "Web import page"
status: pending
priority: P2
effort: "6h"
dependencies: [6]
---

# Phase 7: Web import page

## Goal

An admin web page lists packs with their direction, creates a pack, and imports a `.json` or `.xlsx` file with a dry run first, showing the same report and errors as the CLI. **Starts only after the web-app plan (`261202-1503-multi-user-web-app`) is done.**

## Context

- Extension points named by the web-app plan (`plans/261202-1503-multi-user-web-app/plan.md` "Extension points for the pipeline plan"): `web::require_admin(&WebUser)`, `/api/admin/*` routes, `web/assets/session.js` (`api(path, init)`), nav in `web/admin.html`. Re-grep these names before editing.
- Routes: phase 3. The admin routes call the same handlers in `crates/worker/src/packs.rs` after `require_admin`, so no proxy and no shared token are needed.

## Files

- Modify: `crates/worker/src/lib.rs` (`/api/admin/packs*` → `packs.rs` handlers behind `require_admin`)
- Create: `web/admin-packs.html`, `web/assets/admin-packs.js`, a vendored Excel reader (`web/assets/vendor/`) used only on this page
- Modify: the web card view, if the web-app plan did not already accept optional `ipa`/`pos` and show `kind`

## Tasks & Steps

1. [ ] Confirm the extension points in merged code.
2. [ ] Routes behind `require_admin`; tests: 401 signed out, 403 non-admin, for every pack path.
3. [ ] Page: packs table (`source → targets`, status, counts), create form, import (choose file → dry run report → "Import" button), errors listed by row/column.
4. [ ] Excel conversion in the browser follows `docs/pack-import-format.md`; a parity test converts the phase 4 `.xlsx` fixtures and compares with the JSON fixtures.
5. [ ] **C6:** import the phase 6 Excel file from the web into a new test pack; same counts as the CLI.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| Browser Excel conversion differs from the CLI | parity test fails | fix the JS to match the fixtures; the format doc is the reference |
| Web-app plan changed the admin helpers | step 1 finds other names | adapt to them; no SQL change |
