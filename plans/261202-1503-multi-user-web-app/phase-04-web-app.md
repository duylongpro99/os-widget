---
phase: 4
title: "Web marketplace"
status: completed
priority: P1
effort: "14h"
dependencies: [1, 3]
---

# Phase 4: Web marketplace

## Goal

Static Vietnamese pages served by the Worker, built from the approved design kit: code sign-in, store, pack
page, library and admin. The web never shows cards as cards, card history or notifications.

## Context

- Design kit approved in phase 1: `docs/web-design-system.md` (§2 page-to-function table, §3 rules, checklist),
  `docs/design/web/tokens.css`, `docs/design/web/prototype.html`.
- Kit rules that bind this phase: tokens only (no hex outside `tokens.css`); component CSS and class names
  copied from the prototype; motion functions copied (`commit`, `toast`, `showBanner`, `sparrow`, `setSparrow`,
  `rollText`, `countTo`, `flyRow`, `scrubScroll`); render with DOM APIs and `textContent`, never `innerHTML`
  with server data; `WhatsUpMock.request` replaced by `api(path, init)`; no demo controls, `#/kitchen` or
  `#/spec`; system fonts; Reduce Motion; keyboard; WCAG AA on all palettes; no horizontal scroll at 360 px.
- API: phase 3. Same origin, cookie session, so `api()` sends `credentials: 'same-origin'` and JSON.

## Files

- Create: `web/index.html` (store, the landing page), `web/pack.html` (`?slug=`), `web/library.html`,
  `web/admin.html`, `web/login.html`
- Create: `web/assets/tokens.css` (copy of the kit's), `web/assets/app.css`, `web/assets/motion.js`
  (motion layer, palette schedule, Sẻ), `web/assets/session.js` (`api()`, 401 → `login.html?next=`, sign-out,
  nav, error banner)
- Create: `web/assets/store.js`, `web/assets/pack.js`, `web/assets/library.js`, `web/assets/admin.js`,
  `web/assets/login.js`

## Page content

- **Đăng nhập**: email + six-digit code; on 204 go to `next` or the store. Errors per the kit.
- **Cửa hàng**: `GET /api/store`; direction filter; card action "Lấy gói" (`POST /api/library/{id}`), "Đã có"
  (link to library) or "Sắp mở bán" (disabled, price shown).
- **Trang gói**: `GET /api/store/{slug}`; samples, sources and licence, same action.
- **Thư viện**: owned packs with switch (`PUT /api/library/{id}`); "Gửi thẻ" and "Nhịp gửi"
  (`PATCH /api/me`); "Từ gần đây" with "Đã thuộc", "Từ đã thuộc" with "Bỏ đánh dấu". On load it PATCHes
  `timezone` from `Intl.DateTimeFormat().resolvedOptions().timeZone` when different.
- **Quản trị**: users and packs tables; description and price edits (`PATCH /api/admin/packs/{slug}`); 403 shows
  the kit's forbidden state. Its nav is the one the pack import follow-up extends.

## Tasks & Steps

1. [x] Shared layer: tokens, app CSS, motion, session, nav.
2. [x] Login page.
3. [x] Store and pack page.
4. [x] Library.
5. [x] Admin.
6. [x] Walk the design doc's checklist page by page with `npx wrangler dev`; record the result in
   `reports/phase-04.md`. This is a conformance pass against the kit, not a test suite.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| Page drifts from the kit | checklist item fails | Fix the page; if the kit is wrong, change the kit first (design doc rule). |
| XSS through pack, word or email text | markup from data | DOM-only rendering. |
| Stale session on a cached page | API 401 | `session.js` sends every 401 to the login page with `next`. |

## Rollback

Remove the `[assets]` block or the files; the API is unaffected.
