---
phase: 4
title: "Web app"
status: pending
priority: P1
effort: "8h"
dependencies: [3]
---

# Phase 4: Web app

## Goal

Static pages in Vietnamese, served by the Worker, where a user signs in with Google only and manages packs,
translation language, interval, on/off, known words and devices; the link page approves a Mac; the admin page
lists users and packs read-only.

## Context

- API from phase 3 (table in `phase-03-worker-auth-and-api.md`). Same origin, so no CORS; still send
  `Authorization: Bearer <await Clerk.session.getToken()>` on every call (token lives 60 s; never cache it).
- Clerk without a bundler: two script tags from the Frontend API (`@clerk/ui@1`, `@clerk/clerk-js@6`, majors
  pinned), `Clerk.load({ ui: { ClerkUI: window.__internal_ClerkUICtor } })`, `Clerk.mountSignIn(el)` (research §3).
- `web/spike.html` from phase 1 is deleted here.

## Files

- Create: `web/index.html` (user page), `web/admin.html`, `web/link.html`
- Create: `web/assets/config.js` (publishable key, Frontend API URL: public values)
- Create: `web/assets/session.js` (load Clerk, `signedIn()`, `api(path, init)` adding the Bearer header and
  JSON handling, sign-out button, shared error banner)
- Create: `web/assets/user.js`, `web/assets/admin.js`, `web/assets/link.js`, `web/assets/app.css`
- Delete: `web/spike.html`

## Page content

- **Trang của tôi** (`index.html`): email and sign-out; "Gửi thẻ từ" on/off; "Chu kỳ" (5-1440 minutes);
  "Ngôn ngữ dịch": "Theo máy" plus every target language of the published packs, labelled with
  `Intl.DisplayNames(['vi'], {type: 'language'})`; packs with switches and word counts; "Từ gần đây" (recent
  list) with a "Đã thuộc" button per word; "Từ đã thuộc" with "Bỏ đánh dấu"; "Thiết bị" with name, created,
  last used and "Huỷ liên kết". On load it PATCHes `timezone` from
  `Intl.DateTimeFormat().resolvedOptions().timeZone` when it differs. Admins see a link to "Quản trị".
- **Liên kết** (`link.html?challenge=…&state=…`): validates both parameters (43-char base64url challenge,
  non-empty state up to 128 chars); after sign-in shows "Liên kết máy Mac này với tài khoản <email>?" with
  "Liên kết" and "Huỷ"; on confirm calls `POST /api/link/start`, then `location = 'whatsup://link?code=' + code
  + '&state=' + state`, and shows "Đã gửi về app, có thể đóng trang này". Bad parameters show an error and no
  button.
- **Quản trị** (`admin.html`): calls the two admin routes; 403 shows "Không có quyền". Users table (email,
  created, devices, enabled packs, last card); packs table (name, status, source language, target languages,
  words by `enrich_status`, translations per language).
- Sign-in screen on every page shows only the Clerk component (Google is the only strategy configured).

## Tasks & Steps

1. [ ] `session.js` and `app.css` (system font, light/dark via `prefers-color-scheme`).
2. [ ] `index.html` + `user.js`; every control writes immediately and shows the saved state or the server
   error.
3. [ ] `link.html` + `link.js`.
4. [ ] `admin.html` + `admin.js`, with a top nav that the pipeline plan extends.
5. [ ] All rendering via `textContent` / DOM APIs, never `innerHTML` with server data.

## Verification

- <!-- Updated: Red Team 2026-12-02 - owner binding is manual --> Locally, bind the owner first: sign in once, then `select owner_bind('<sub>')` in the local
  database; otherwise no account is admin.
- `npx wrangler dev` (local Supabase) and a browser: sign in, toggle each control, reload and see it kept;
  link page with a hand-made challenge redirects to `whatsup://link?...` (the app ignores it until phase 5).
- Non-admin session on `admin.html` shows "Không có quyền" (simulate by setting `ADMIN_EMAIL` to another
  address in `.dev.vars`).

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| Clerk CDN majors change | blank sign-in | Majors pinned in URLs; note in setup guide. |
| Admin packs table re-implements counts | numbers differ from pipeline pages | Render exactly what `pack_counts()` returns via `GET /api/admin/packs`. <!-- Updated: Red Team 2026-12-02 - shared pack_counts --> |
| Dev instance "dev browser" query param breaks the link page parameters | missing `challenge` after sign-in | Store `challenge` and `state` in `sessionStorage` before mounting sign-in and read them back after. |
| XSS through word or device names | rendered markup | DOM-only rendering (task 5). |

## Rollback

Remove the `[assets]` block or the files; API unaffected.
