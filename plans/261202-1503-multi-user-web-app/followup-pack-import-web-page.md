# Follow-up: pack import web page

<!-- Follow-up, not a phase of this plan: `ak plan` does not track it. -->

Moved here from phase 7 of the pack import plan by owner decision, 2026-12-12. Estimated effort 6h, priority P2.

## Goal

An admin web page lists packs with their direction, creates a pack, and imports a `.json` or `.xlsx` file with a dry run first, showing the same report and errors as the CLI. **Starts only after this marketplace plan is done** and the pack import plan ([`261202-1505-enrichment-pipeline`](../261202-1505-enrichment-pipeline/plan.md)) has shipped its phases 1 to 6.

## Context

- Extension points made by this plan: `web::require_admin(&WebUser)`, `/api/admin/*` routes, `web/assets/session.js` (`api(path, init)`, cookie session), nav in `web/admin.html`. Re-grep these names before editing.
- The page follows the design kit (`docs/web-design-system.md`); add its screen to the kit first if it is missing.
- Routes: [pack import phase 3](../261202-1505-enrichment-pipeline/phase-03-worker-pack-routes.md). The admin routes call the same handlers in `crates/worker/src/packs.rs` after `require_admin`, so no proxy and no shared token are needed.

## Files

- Modify: `crates/worker/src/lib.rs` (`/api/admin/packs*` → `packs.rs` handlers behind `require_admin`)
- Create: `web/admin-packs.html`, `web/assets/admin-packs.js`, a vendored Excel reader (`web/assets/vendor/`) used only on this page
- Modify: the web card view, if this plan did not already accept optional `ipa`/`pos` and show `kind`

## Tasks & Steps

1. [ ] Confirm the extension points in merged code.
2. [ ] Routes behind `require_admin` (401 signed out, 403 non-admin, for every pack path).
3. [ ] Page: packs table (`source → targets`, status, counts), create form, import (choose file → dry run report → "Import" button), errors listed by row/column.
4. [ ] Excel conversion in the browser follows `docs/pack-import-format.md` and must give the same JSON as the CLI for the fixtures in `crates/cli/tests/fixtures/pack-import/`.
5. [ ] **Done when:** the 20-item Excel file of pack import phase 6 imports from the web into a new test pack with the same counts and the same errors as the CLI; the test pack is then unpublished and deleted.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| Browser Excel conversion differs from the CLI | parity test fails | fix the JS to match the fixtures; the format doc is the reference |
| This plan changed the admin helpers | step 1 finds other names | adapt to them; no SQL change |
