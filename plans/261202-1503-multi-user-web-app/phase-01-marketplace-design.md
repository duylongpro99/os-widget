---
phase: 1
title: "Marketplace screens in the design kit"
status: completed
priority: P1
effort: "8h"
dependencies: []
---

# Phase 1: Marketplace screens in the design kit

## Goal

The approved design kit gains the screens this plan builds and loses the ones it no longer builds, so phase 4
copies from one reference. The owner approves the result before phase 4 starts.

## Context

- Kit: `docs/web-design-system.md` (rules, page-to-function table §2, components §9 and checklist),
  `docs/design/web/tokens.css`, `docs/design/web/prototype.html` (`#/kitchen`, `#/spec`),
  `docs/design/web/mock-data.js`.
- The kit already reserves a place for an "đã mua" label on the pack card (component 8, `packCardHTML`) and
  says the pack page must look like a product worth paying for. It never designed buying, prices or a store.
- Screens now dropped: link page (`renderLink`, `linkBodyHTML`, `linkStepsHTML`), devices (`devicesHTML`),
  translation languages (`langsHTML`), Clerk sign-in (`clerkHTML`), pipeline pages (already unused).
- Demos are local HTML files, never published artifacts (owner preference).

## New screens

1. **Đăng nhập bằng mã**: Sẻ and greeting as today; email field; six-box code input (paste fills all, auto
   submit on the sixth digit); one-line hint with an `infoTip`: open What's up on the Mac, "Mã đăng nhập web".
   States: wrong code (attention Sẻ, boxes shake under Reduce Motion rules; one `invalid_code` state also covers an expired or used-up code, as the API does not tell them apart), network.
2. **Cửa hàng** (store): grid of pack cards; filter chips by direction (`en → vi`, …); each card shows name,
   direction, item count, kinds breakdown as numbers, price ("Miễn phí" or price) and one action: "Lấy gói",
   "Đã có" (to library) or "Sắp mở bán" (disabled). Adding plays a short "fly to library" motion and the Sẻ
   `new` state.
3. **Trang gói** (pack page): name, direction, description, counts, up to six sample items (word, IPA or kind,
   one translated gloss per target language), sources and licence (existing "Nguồn và giấy phép"), the same
   action as the card.
4. **Thư viện** (library): owned packs with their switch (existing pack card with the "đã có" label), sending
   on/off, interval (existing `intervalBody`), recent words with "Đã thuộc" and known words with "Bỏ đánh dấu"
   (existing `recentHTML`, `knownHTML`), a stats row. Empty state: "Chưa có gói nào" with a link to the store.
5. **Quản trị**: existing users and packs tables, users table gains "Gói đã có"; packs table drops the enrich
   status column and gains editable description and price (inline commit with the three save states).
6. Top nav for signed-in pages: Cửa hàng, Thư viện, Quản trị (admins only), sign-out.

## Files

- Modify: `docs/design/web/prototype.html` (routes `#/login`, `#/store`, `#/pack/<slug>`, `#/library`,
  `#/admin`; new components in `#/kitchen` with every state; remove dropped screens)
- Modify: `docs/design/web/mock-data.js` (store, pack page, library, login code endpoints in the shape of phase
  3's API, error codes `invalid_code`, `not_for_sale`)
- Modify: `docs/web-design-system.md` (page-to-function table, new components, copy for the new states, remove
  dropped screens and the pipeline section)
- Modify: `docs/tickets/web-app-prototype-design.md` (note: marketplace revision 2026-12-13)

## Tasks & Steps

1. [x] Store, pack page and library screens using only existing tokens and component classes; a new class only
   where no component fits, added to the kit with its states.
2. [x] Code sign-in screen and its error states.
3. [x] Admin edits for description and price.
4. [x] Remove dropped screens and their mock endpoints.
5. [x] Update the design doc and the ticket note.
6. [x] **Gate:** (approved 2026-12-13) the owner opens `prototype.html` locally and approves. Record the approval date in the design
   doc header. Phase 4 does not start before it.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| Store looks like a generic shop, not What's up | owner rejects | Keep Sẻ, the palettes and the Aurora background; one action per card. |
| New screens drift from the kit's motion rules | checklist in the design doc fails | Reuse `commit`, `flyRow`, `countTo`, `setSparrow`; no looping motion. |

## Rollback

Revert the kit files; nothing else depends on them until phase 4.
