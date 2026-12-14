# Phase 4 report: Web marketplace

Date: 2026-12-13. Status: done. Nothing was committed or deployed.

## Built

The site is plain static files under `web/`. There is no build step and no framework. The Worker serves the files through the
`[assets]` block. Cloudflare serves `web/x.html` at `/x` and redirects `/x.html` there with a 307, so the links use
`/`, `/pack?slug=`, `/library`, `/admin` and `/login`.

| File | Content |
|---|---|
| `index.html`, `pack.html`, `library.html`, `admin.html`, `login.html` | Each page has the same shell: skip link, aurora, progress line, cursor ring and halo, `#topbar` (not on the login page), `#banners`, `#app`, `#toasts` and `#sr-live`. |
| `assets/tokens.css` | A byte-for-byte copy of `docs/design/web/tokens.css` (checked with `cmp`). |
| `assets/app.css` | The prototype's `<style>` block, without the demo, kitchen sink and spec rules and without `--demo-h`. It adds a few classes that replace the prototype's inline styles, the skip-link focus style, and cross-document View Transitions (off under Reduce Motion). |
| `assets/motion.js` | Loaded synchronously in `<head>`, so the palette, dark mode and `rm` are set before the first paint. It holds the DOM helper `h()`, the palette schedule (`paletteOrder`, `paletteAt`), `sparrow` and `setSparrow` plus blinking, `rollText`, `countTo`, `flyRow`, `collapseRow`, `scrubScroll`, and the whole motion layer (reveal, segment indicator, aurora, cursor, spotlight, magnetic buttons, ripple, tooltip placement, topbar frosting). |
| `assets/session.js` | `api(path, init)` sends `credentials: 'same-origin'` and JSON; an object `body` is sent as JSON, and 204 resolves to `null`. Errors reject with `{error, status}`. The file also has `ERR`, the save status, `commit`, `toast` (with undo and Ctrl Z), the banners, the topbar and nav ("Quản trị" only for admins, the owned-pack count next to "Thư viện"), the avatar menu with "Đăng xuất", `boot()`, and shared pieces (`letters`, `infoTip`, empty and error panels, the pack header, the skeleton card). |
| `assets/store.js` | The store (direction chips, cards, `acquire`). The pack page also loads it for the price, action and `acquire` pieces. |
| `assets/pack.js`, `library.js`, `admin.js`, `login.js` | One file per page, ported from the prototype functions listed in §2 of the design doc. |

All server data is rendered with DOM APIs and `textContent`. The only `innerHTML` is a `<template>` parse of the static
icon and Sẻ markup that ships with the app (`fromStatic`). Pages never show cards, card history or notifications.

401 handling: `session.js` sends a 401 that arrives before the page has a session (the first `GET /api/me`) straight to
`/login?next=<path>`. A 401 that arrives later, for example on a write, reverts the value and shows the kit's session
banner. Its "Đăng nhập lại" button links to the same `/login?next=` URL, so the page and the value it put back stay in view, as
the kit's banner requires. The login page accepts `next` only when it is a same-site path.

## Real API vs mock: differences the pages adapt to

1. **Timestamps are ISO strings**, not epoch milliseconds (`sent_at`, `known_at`, `created_at`, `last_sent_at`).
   The pages convert them with `toMs()`.
2. **`GET /api/admin/users`** returns `{id, email, is_owner, created_at, devices, packs, last_sent_at}`. `packs` is a
   **count**, not a list of names, and the last card is **`last_sent_at`**, not `last_card_at`. The "Gói đã có" column
   therefore shows a number (right-aligned, sortable).
3. **`GET /api/admin/packs`** has no `id`, and its `counts` has the `pack_counts` shape
   `{words: {pending, done, failed, total}, translations}`, not `{total, kinds}`. "Số mục" shows `counts.words.total`.
4. **`PATCH /api/admin/packs/{slug}`** answers with `pack_info`, which has no `description` or `price_vnd`. The page keeps
   its own value after a successful save.
5. **Sample entries omit `kind` for words.** A stored entry without a kind is a word, as in `store_counts`. The pack page
   treats a missing kind as `word`, so words show their IPA.
6. **Error codes:** the API also answers `invalid_body`, `invalid_filter`, `invalid_settings` and `invalid_patch` (the mock
   used `bad_request`). Codes that are not in `ERR` show the `server_error` sentence. On sign-in, `invalid_body` is shown as
   `invalid_code`. A 5xx (including the Worker's 502) is treated as `server_error`.
7. **`PATCH /api/me` answers 200 with the new state.** The timezone sync stores the returned `timezone`.
8. **Writes need `Origin == WEB_ORIGIN`.** Same-origin `fetch` sends it, so no page code is needed. For the local run,
   `WEB_ORIGIN=http://localhost:8787`.
9. `user_words` rows have no target language, so the gloss gets `lang` set to the pack's first target language, which
   the page looks up from the store list.

## Conformance pass (step 6)

**Setup**

- Supabase: `supabase start -x studio,vector,logflare,imgproxy,edge-runtime --ignore-health-check` followed by
  `supabase db reset`.
- Worker: `npx wrangler@4 dev --port 8787 --ip localhost --local`, with a temporary gitignored
  `crates/worker/.dev.vars` that held the local URL and keys, `WEB_ORIGIN` and a local `PUBLISH_TOKEN`.
- Seed data was created through the API: the publish routes created, imported and published packs. The free pack
  `en-idioms` has the name `Thành ngữ tiếng Anh <b>test</b>` and a description containing `<img onerror>` as an XSS
  probe. `ja-n5` costs 49.000 ₫, and `en-travel` is a draft.
- A new user registered with `POST /account/register`. The owner was bound with `owner_bind`. SQL inserted an owner
  device and some word state (six `vocab_tick_user` sends, then one word marked known), because no API does this.
- Sign-in used codes from `POST /me/login-code`.

**How the pages were checked:** headless Chrome through `playwright-core` at 1280 px and at 360 px, in light and dark
mode, with Reduce Motion emulated at 360 px. Accessibility was checked with axe-core (`wcag2a` and `wcag2aa` tags).

**Cleanup:** wrangler was stopped, `supabase stop` was run and `.dev.vars` was deleted. I stopped and restarted the
stack once, after the controller had stopped it mid-walk.

**Screenshots** (session scratchpad, not kept in the repo):
`/private/tmp/claude-501/s/646074578173/scratchpad/pw/shots-phase04/`. The folder has 31 files: `<page>-desktop*.png`,
`<page>-360-light.png`, `<page>-360-dark.png`, `login-wrong-code.png`, `pack-not-found.png`, `store-after-acquire.png`,
`admin-forbidden.png`, `library-offline-banner.png`, `library-session-banner.png` and
`banner-{network,session}-360-{light,dark}.png`.

### Checklist (§11) by page

| Check | Login | Store | Pack | Library | Admin |
|---|---|---|---|---|---|
| No hex colour, spacing or duration outside tokens | pass¹ | pass¹ | pass¹ | pass¹ | pass¹ |
| Every write has three save states; an error reverts and offers "Thử lại" | n/a (errors shown in the form) | pass ("Lấy gói" goes saving → saved → toast) | pass | pass (send switch, interval, pack switch, known and unknown; a network loss reverted "Gửi thẻ" and showed "Thử lại") | pass (description saved; price `-5` refused at once with `aria-invalid`; price saved) |
| Server data only through `textContent` | pass | pass (`<b>test</b>` rendered as text) | pass (no `<img>`, no dialog) | pass | pass |
| Keyboard: chips, code boxes and tabs move with arrow keys; Escape closes the menu; focus always visible | pass (arrow keys and Backspace in the boxes; paste fills all six and sends) | pass (ArrowRight moves the checked chip and focus) | pass | pass (tabs move with arrow keys; 19 Tab stops, all with a 2 px outline) | pass (sort buttons keep focus) |
| Reduce Motion: nothing slides, shakes, flies or follows the scroll | pass (only opacity fades) | pass | pass | pass (no `.flyer`; running effects are opacity, colour or fade only) | pass |
| 360 px: no horizontal scroll, top bar does not overlap | pass (0 px) | pass (0 px, no overlap) | pass | pass | pass (table turns into cards) |
| Light and dark | pass | pass | pass | pass | pass |
| No console errors | pass² | pass² | pass² | pass² | pass² |
| axe WCAG A/AA violations | 0 | 0 | 0 | 0³ | 0 |

1. A strict grep for hex colours in `app.css`, the scripts and the HTML found none. Four prototype colour literals were
   replaced with tokens; see "Kit issues" below. Pixel sizes and durations that the prototype writes out (`10px`,
   `560ms` and others) were kept unchanged as approved kit values.
2. Chrome logs `Failed to load resource` for expected HTTP answers: 401 for a signed-out visitor, 400 for a wrong code,
   404 for an unknown pack, 403 when a plain user calls an admin endpoint. There were no script errors and no
   `pageerror` events.
3. The first run flagged the scroll-scrubbed "Từ của bạn" panel while it was below the fold and still mostly transparent
   (by design). After scrolling it into view, there are 0 violations. axe leaves contrast "incomplete" on the blurred
   and gradient surfaces it cannot measure. Those pairs are the token pairs already proven in the kit's `#/spec`
   contrast table.

### Flows verified

- **Sign-in and redirects**
  - Opening `/library` signed out goes to `/login?next=%2Flibrary`.
  - A non-gmail address gives "Email phải là một địa chỉ gmail."
  - A wrong code shakes the boxes, marks all six `aria-invalid`, shows the kit sentence, puts focus back on the first
    box and switches Sẻ to `attention`.
  - Pasting the real code signs in and lands on `/library`.
  - The library then sent `PATCH /api/me {"timezone":"Asia/Saigon"}` once, because the stored value was `UTC`.
- **Store**
  - Owned packs show "Đã có", free packs "Lấy gói", and the priced pack "49.000 ₫" with a disabled "Sắp mở bán".
  - "Lấy gói" flies the card header to "Thư viện" and turns the card to "Đã có". The nav count rolls from 0 to 1, Sẻ
    in the logo switches to `new`, and the toast reads "Đã thêm “…” vào Thư viện".
- **Pack page**
  - It shows six samples (IPA for words, a badge for the other kinds), sources and licence, and the same action.
  - `?slug=does-not-exist` gives "Không tìm thấy gói" with "Về Cửa hàng".
- **Library**
  - Turning "Gửi thẻ" off changes the label to "Tạm dừng", switches Sẻ to `quiet` and shows the "Đang tạm dừng" warning.
  - A preset interval gives "15 phút" and "≈ 96 thẻ mỗi ngày".
  - Turning the only pack off shows "Chưa bật gói nào".
  - Marking a word known flies the row to the known tab and shows a toast with an undo; Ctrl Z restores it.
  - Unmarking a word sent within 7 days puts it back in "Gần đây". Searching for a missing word gives the empty state.
- **Banners**
  - Network loss (browser offline): the write reverts, the "Mất kết nối mạng." banner appears and the brand Sẻ switches
    to `offline`. "Thử kết nối lại" clears the banner and shows "Đã kết nối lại".
  - Session ended (the `web_sessions` row was deleted): the next interval change reverts, and the warning banner links
    to `/login?next=%2Flibrary`. Signing in again returns to `/library`.
- **Admin**
  - A plain user sees "Không có quyền" with their email, and no "Quản trị" link. `GET /api/admin/users` and
    `GET /api/admin/packs` answer 403 for that user.
  - The owner sees the users table (sorting by column, accent-insensitive search), the packs table and inline edits.
- **Account menu:** Enter opens it and focuses "Đăng xuất"; Escape closes it and returns focus to the avatar. Signing
  out goes to `/login` with the "Đã đăng xuất" toast, and `/api/me` answers 401 afterwards.

## Kit issues found (fixed in `web/` only, since `docs/**` was out of scope)

1. **Banner button has an invisible label.** The kit's rule `.banner .btn { background: currentColor }` breaks the
   label, because `.btn` sets `color: var(--base)`, so the background takes the same colour as the label text. The
   web uses `--err` (network) and `--warn` (session) as the background with `--base` text instead, which gives AA in
   light and dark. Fix the prototype the same way.
2. **Colour literals in the prototype CSS were replaced with tokens:**
   - `.panel` and `.dock-card` borders: `#fff` became `--surf-solid`.
   - Avatar text: `#1f2430` became `--ink`. In dark mode the old value put dark text on the dark gradient.
   - Switch knob shadow and the frosted topbar shadow: `rgba(...)` became `--shadow-1`.
   - The Sẻ mask uses the keywords `white` and `black`.
3. **Reduce Motion missed the tick drawing.** The motion spec says "Đã lưu" appears at once under Reduce Motion, but
   the CSS kept the tick-draw animation. `html.rm .save[data-s="saved"] svg path { animation: none }` was added.

## API gaps

None blocks a page. Notes for later:

- `GET /api/admin/packs` and the `PATCH` answer use two different shapes (see differences 3 and 4).
- `user_words` has no gloss language (difference 9).

## Unresolved questions

- The screenshots live only in the session scratchpad. Should they be kept somewhere in the repo (for example under
  `plans/.../reports/`)?
- Should the kit (`docs/design/web/prototype.html`) be updated with the three fixes above? The design doc says the kit
  is fixed first. This phase was not allowed to edit `docs/**`.

## Follow-up (controller, 2026-12-13)

The three kit issues above were applied to `docs/design/web/prototype.html` the same way as in `web/assets/app.css`
(banner button colours, four colour literals to tokens, Reduce Motion on the save tick). Screenshots were not
kept in the repo.
