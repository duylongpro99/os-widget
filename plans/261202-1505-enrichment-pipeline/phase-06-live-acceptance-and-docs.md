---
phase: 6
title: "Live acceptance and docs"
status: pending
priority: P1
effort: "5h"
dependencies: [4, 5]
---

# Phase 6: Live acceptance and docs

## Goal

Ship the migration, Worker and app, prove C1 to C5 on the live project, and document the import.

## Files

- Create: `plans/261202-1505-enrichment-pipeline/reports/acceptance.md`
- Modify: `docs/architecture.md` (§4.4 import as a writer of the pack tables, §4.1 routes, vocab `kind` rule), `docs/setup-guide.md` (section "Nhập gói từ file"), link `docs/pack-import-format.md`

## Tasks & Steps

1. [ ] Install the phase 5 app build first (old builds drop cards without `ipa`).
2. [ ] Backup, then push the migration (`migration list --linked` clean first); deploy the Worker.
3. [ ] **C1:** `pack create import-test --name "Import test" --source en --target vi`; `pack status` shows `en → vi`; a `target_lang: "ja"` file is rejected with nothing written.
4. [ ] **C2:** `pack template` both formats; both import cleanly in dry run.
5. [ ] **C3:** import a 20-item Excel file (words, phrases, idioms, collocations); re-import → all unchanged; edit one gloss → 1 updated.
6. [ ] **C4:** a file with three broken rows → three errors with rows and columns, SQL count of the pack unchanged.
7. [ ] Extension check: `pack targets import-test vi,ja`; import a two-item `ja` file; `pack status` shows both languages.
8. [ ] **C5:** publish the test pack (or import into `english`), let the sender pick an idiom; screenshot popup, widget and detail with Vietnamese.
9. [ ] Docs; unpublish or delete `import-test` as the owner prefers.

## Verification

- `reports/acceptance.md` with commands, outputs and screenshots per criterion.
