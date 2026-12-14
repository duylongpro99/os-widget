# Phase 1 report: marketplace design

Date: 2026-12-13. Steps 1 to 5 are done. Step 6 (owner approval) is still open.

## What changed

- `docs/design/web/prototype.html` now has these routes: `#/login` (email and six-box code), `#/store`,
  `#/pack/<slug>`, `#/library`, `#/admin` (users) and `#/admin/packs` (inline description and price). The top
  nav has Cửa hàng, Thư viện (with an owned-pack count), Quản trị (admins only) and sign-out in the avatar menu.
  `#/kitchen` shows 14 components with every state. `#/spec` lists the updated motion table and three flows.
- Removed: the link page, devices, translation languages, Clerk sign-in, the preview card, inline confirm, and
  the pipeline pages, together with their CSS and their mock endpoints.
- New classes (all in the kitchen with their states): `.code`, `.input.cell`, `.tlink[aria-current]` and
  `.pack .foot`. No new hex colours were added; the only hex values outside `tokens.css` are ones that were
  already approved (avatar, the sparrow mask, and the contrast table on `#/spec`).
- Motion reuses `commit`, `flyRow`, `rollText`, `countTo` and `setSparrow`. Taking a pack flies the pack's name
  into "Thư viện" and puts Sẻ in the `new` state. A wrong code shakes the boxes once. Reduce Motion turns both off.
- `docs/design/web/mock-data.js` now matches the phase 3 API: login, logout, me, store, library, words, known
  and admin.
- `docs/web-design-system.md` has a page-to-function table, the 14-component table, copy for the new states,
  and updated motion and layout sections. The pipeline section is removed. The ticket has a note for the
  marketplace revision.

## Verification

- `node --check` passes on `mock-data.js` and on all three inline scripts.
- In headless Chrome I walked through the flows below with no console or page errors:
  - Sign-in: wrong code, expired code by paste, network error, then a successful sign-in.
  - Store: direction filter, taking a pack, and a failed take followed by "Thử lại" (on both the store and the
    pack page).
  - A priced pack shows a disabled button. An unknown pack slug shows the 404 state.
  - Library: switching a pack, the interval and sending; "Đã thuộc" with undo.
  - Admin: a non-admin sees the forbidden state. An invalid price is rejected. A price save goes through
    saving, saved and idle. A failed description save reverts.
  - Kitchen and spec pages.
- At 360 px with Reduce Motion, no route scrolls horizontally.

## Open questions for later phases

- `pack_counts()` has no per-kind counts. The store cards and the pack page show `counts.kinds`, so
  `store_list` and `store_pack` need to return them (phase 2/3).
- Phase 3 returns `invalid_code` for every code failure. The kit also designs `code_expired`. Either the API
  adds that code, or the `invalid_code` copy has to cover the expired case too.
- Phase 3 leaves the word list row shape open. The mock defines it as
  `{pack_id, source_lang, word, gloss, sent_at, known_at}`.
