/* What's up web app: API access, the session, the top bar and nav, banners, save status, toasts,
   and the pieces every page shares. Loaded after motion.js. Guide: docs/web-design-system.md. */
'use strict';

/* =====================================================================
   HELPERS
   ===================================================================== */
/* Cloudflare serves web/x.html at /x (and redirects /x.html there), so links use the short paths. */
const PAGE = { store: '/', pack: '/pack', library: '/library', admin: '/admin', login: '/login' };
const packUrl = slug => PAGE.pack + '?slug=' + encodeURIComponent(slug);
/** Timestamps from the API are ISO strings; null stays null. */
const toMs = t => { if (t === null || t === undefined || t === '') return null; const v = typeof t === 'number' ? t : Date.parse(t); return Number.isFinite(v) ? v : null; };
const dmy = t => new Date(toMs(t)).toLocaleDateString('vi-VN', { day: '2-digit', month: '2-digit', year: 'numeric' });
const fold = s => String(s ?? '').toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/đ/g, 'd');
const DN = new Intl.DisplayNames(['vi'], { type: 'language' });
const langName = c => { let s = c; try { s = DN.of(c) || c; } catch (e) { /* not a language code: show it as is */ } return s.charAt(0).toUpperCase() + s.slice(1); };
const GREETINGS = ["What's up!", 'Yo!', 'Ê!', 'Hey!'];
const greeting = () => GREETINGS[Math.floor(Math.random() * GREETINGS.length)];
function rel(t) {
  const ms = toMs(t);
  if (!ms) return 'chưa có';
  const d = Date.now() - ms, m = Math.round(d / 60000);
  if (m < 1) return 'vừa xong';
  if (m < 60) return m + ' phút trước';
  const hr = Math.round(m / 60); if (hr < 24) return hr + ' giờ trước';
  const days = Math.round(hr / 24); if (days < 30) return days + ' ngày trước';
  return dmy(ms);
}
function announce(msg) { const el = $('#sr-live'); if (!el) return; el.textContent = ''; setTimeout(() => { el.textContent = msg; }, 30); }

/* Session state shared by the page scripts. */
const S = {
  me: null,            // GET /api/me: {email, is_admin, vocab_enabled, interval_minutes, timezone}
  owned: null,         // number of owned packs, shown next to "Thư viện" once known
  active: null,        // nav key of this page
  banner: null,        // 'network' | 'session' | null
  saves: {},           // key -> {s, retry, t}
  undo: null,
  reload: null         // the page's loader, run again after reconnecting
};

/* =====================================================================
   API: same origin, cookie session, JSON. Rejects with {error, status}; a 204 resolves to null.
   ===================================================================== */
const ERR = {
  network: 'Không kết nối được tới máy chủ.',
  unauthorized: 'Phiên đăng nhập đã hết hạn.',
  server_error: 'Máy chủ gặp lỗi.',
  not_found: 'Không tìm thấy dữ liệu.',
  forbidden: 'Bạn không có quyền làm việc này.',
  invalid_code: 'Mã không đúng, đã hết hạn hoặc đã sai quá 5 lần. Xem mã đang hiện trên Mac hoặc lấy mã mới.',
  not_for_sale: 'Gói này chưa mở bán.'
};
const errText = code => ERR[code] || ERR.server_error;
function loginUrl() {
  const here = location.pathname + location.search;
  return PAGE.login + (here === PAGE.store ? '' : '?next=' + encodeURIComponent(here));
}
/** `init` is a fetch init; an object `body` is sent as JSON. `quiet: true` skips the page banner and the
    401 handling (the sign-in form shows its own errors). */
async function api(path, init = {}) {
  const { quiet = false, body, ...rest } = init;
  const headers = { Accept: 'application/json', ...(rest.headers || {}) };
  const opts = { ...rest, headers, credentials: 'same-origin' };
  if (body !== undefined) { headers['Content-Type'] = 'application/json'; opts.body = typeof body === 'string' ? body : JSON.stringify(body); }
  let r;
  try { r = await fetch(path, opts); } catch (e) {
    if (!quiet) showBanner('network');
    throw { error: 'network', status: 0 };
  }
  if (!quiet && S.banner === 'network') clearBanner();
  if (r.status === 204) return null;
  let data = null;
  try { data = await r.json(); } catch (e) { data = null; }
  if (r.ok) return data;
  const code = r.status === 401 ? 'unauthorized' : r.status >= 500 ? 'server_error' : (data && typeof data.error === 'string' ? data.error : 'server_error');
  if (code === 'unauthorized' && !quiet) sessionLost();
  throw { error: code, status: r.status, message: data && data.message };
}
/** Before the page has a session the visitor goes straight to sign-in; later the banner offers it, so the
    page (and any value just put back) stays in view. */
function sessionLost() {
  if (!S.me) { location.replace(loginUrl()); return; }
  showBanner('session');
}

/* =====================================================================
   SAVE STATUS + COMMIT + TOAST
   ===================================================================== */
function fillSave(el, key) {
  const st = S.saves[key] || { s: 'idle' };
  el.dataset.s = st.s;
  if (st.s === 'saving') el.replaceChildren(h('span', { class: 'spin', 'aria-hidden': 'true' }), 'Đang lưu…');
  else if (st.s === 'saved') el.replaceChildren(icon('check'), 'Đã lưu');
  else if (st.s === 'error') el.replaceChildren(h('span', { 'aria-hidden': 'true', text: '!' }), 'Không lưu được, đã trả về giá trị cũ. ',
    h('button', { class: 'retry', type: 'button', text: 'Thử lại', on: { click: () => { const x = S.saves[key]; if (x && x.retry) x.retry(); } } }));
  else el.replaceChildren();
  /* Restart the fade of "Đã lưu" when the element is reused. */
  if (st.s === 'saved') { el.style.animation = 'none'; void el.offsetWidth; el.style.animation = ''; }
  return el;
}
/** The save label next to a control: idle, saving, saved (fades after 1.8 s) or error with "Thử lại". */
function saveEl(key) { return fillSave(h('span', { class: 'save', 'data-save': key, role: 'status' }), key); }
function setSave(key, s, extra = {}) {
  clearTimeout((S.saves[key] || {}).t);
  S.saves[key] = { s, ...extra };
  if (s === 'saved') S.saves[key].t = setTimeout(() => setSave(key, 'idle'), 2000);
  $$('[data-save]').filter(el => el.dataset.save === key).forEach(el => fillSave(el, key));
}
/** Optimistic write: change the UI now, save in the background, put the old value back on error. */
async function commit({ key, apply, revert, call, done }) {
  apply();
  setSave(key, 'saving');
  try {
    const r = await call();
    setSave(key, 'saved');
    if (done) done(r);
    return true;
  } catch (e) {
    revert(e);
    setSave(key, 'error', { code: e.error, retry: () => commit({ key, apply, revert, call, done }) });
    announce('Không lưu được. ' + errText(e.error) + ' Đã trả về giá trị cũ.');
    if (e.error === 'server_error') toast('Máy chủ gặp lỗi khi lưu. Bấm Thử lại.', { err: true });
    return false;
  }
}
function toast(msg, { undo, err, ms = 4200 } = {}) {
  const host = $('#toasts');
  const el = h('div', { class: 'toast' + (err ? ' err' : ''), role: 'status' }, h('span', { text: msg }));
  if (undo) el.append(h('button', { class: 'btn sm', type: 'button', text: 'Hoàn tác', on: { click: () => { if (S.undo) S.undo.fn(); } } }), h('span', { class: 'bar', 'aria-hidden': 'true' }));
  host.appendChild(el);
  while (host.children.length > 3) host.firstElementChild.remove();
  announce(msg + (undo ? '. Bấm Hoàn tác hoặc Ctrl Z để huỷ.' : ''));
  const bar = $('.bar', el);
  if (bar && !reduced()) bar.animate([{ transform: 'scaleX(1)' }, { transform: 'scaleX(0)' }], { duration: ms, easing: 'linear', fill: 'forwards' });
  const close = () => { el.classList.add('out'); setTimeout(() => el.remove(), 200); if (S.undo && S.undo.el === el) S.undo = null; };
  if (undo) S.undo = { el, fn: () => { close(); undo(); } };
  let t = setTimeout(close, ms);
  el.addEventListener('mouseenter', () => clearTimeout(t));
  el.addEventListener('mouseleave', () => { t = setTimeout(close, 1500); });
  el.addEventListener('focusin', () => clearTimeout(t));
  return el;
}
/** A toast that waits for the next page (signed in, signed out). */
function flash(msg) { try { sessionStorage.setItem('wu-flash', msg); } catch (e) { /* storage off: no toast */ } }
function showFlash() {
  let msg = null;
  try { msg = sessionStorage.getItem('wu-flash'); sessionStorage.removeItem('wu-flash'); } catch (e) { return; }
  if (msg) toast(msg);
}

/* =====================================================================
   BANNER (network, session)
   ===================================================================== */
function showBanner(kind) {
  const host = $('#banners'); if (!host) return;
  S.banner = kind;
  if (kind === 'network') {
    const btn = h('button', { class: 'btn sm', type: 'button', on: { click: () => reconnect(btn) } }, h('span', { text: 'Thử kết nối lại' }));
    host.replaceChildren(h('div', { class: 'banner', role: 'alert' }, sparrow('offline'),
      h('span', {}, h('b', { text: 'Mất kết nối mạng.' }), ' Thay đổi chưa lưu đã được trả về giá trị cũ.'), h('span', { class: 'sp' }), btn));
  } else {
    host.replaceChildren(h('div', { class: 'banner warn', role: 'alert' }, sparrow('attention'),
      h('span', {}, h('b', { text: 'Phiên đăng nhập đã hết.' }), ' Đăng nhập lại để tiếp tục; cài đặt của bạn vẫn còn nguyên.'), h('span', { class: 'sp' }),
      h('a', { class: 'btn sm', href: loginUrl() }, h('span', { text: 'Đăng nhập lại' }))));
  }
  updateBrandSparrow();
}
function clearBanner() { S.banner = null; const host = $('#banners'); if (host) host.replaceChildren(); updateBrandSparrow(); }
async function reconnect(btn) {
  btn.disabled = true;
  try {
    await api('/api/me');
    clearBanner(); toast('Đã kết nối lại');
    if (S.reload) S.reload();
  } catch (e) { btn.disabled = false; }
}

/* =====================================================================
   TOP BAR AND NAV (component 2)
   ===================================================================== */
const NAV = [['store', PAGE.store, 'Cửa hàng'], ['library', PAGE.library, 'Thư viện'], ['admin', PAGE.admin, 'Quản trị']];
/** Main nav: "Quản trị" only for admins; the library link carries the number of owned packs once known. */
function navEl() {
  return h('nav', { class: 'row nowrap', 'aria-label': 'Trang chính' }, NAV.filter(([k]) => k !== 'admin' || S.me.is_admin).map(([k, href, label]) =>
    h('a', { class: 'tlink', id: 'nav-' + k, href, 'aria-current': S.active === k ? 'page' : null }, label,
      k === 'library' && S.owned !== null ? [' ', h('span', { class: 'count-pill roll', id: 'lib-n', text: String(S.owned) })] : null)));
}
function renderTopbar() {
  const tb = $('#topbar'); if (!tb) return;
  const email = S.me.email || '', ini = email.slice(0, 1).toUpperCase();
  const menu = h('div', { class: 'umenu', id: 'umenu', inert: true },
    h('div', { class: 'who' }, h('span', { class: 'avatar', 'aria-hidden': 'true', text: ini }), h('span', { class: 'email', text: email })),
    h('button', { class: 'btn ghost sm', type: 'button', id: 'signout', text: 'Đăng xuất', on: { click: signOut } }));
  tb.replaceChildren(h('div', { class: 'inner' },
    h('a', { class: 'brand', href: PAGE.store, 'aria-label': "What's up, về Cửa hàng" }, sparrow('idle', 'brand-bird track'), h('span', { text: "What's up" })),
    h('div', { class: 'topmid' }, navEl()),
    h('div', { class: 'user row nowrap' },
      h('button', { class: 'avatar-btn', type: 'button', id: 'menu-btn', 'aria-haspopup': 'true', 'aria-expanded': 'false', 'aria-controls': 'umenu', 'aria-label': 'Tài khoản ' + email,
        on: { click: () => toggleMenu() } }, h('span', { class: 'avatar', 'aria-hidden': 'true', text: ini })),
      menu)));
  tb.hidden = false;
  updateBrandSparrow();
}
function toggleMenu(force) {
  const m = $('#umenu'), b = $('#menu-btn'); if (!m || !b) return;
  const open = force ?? !m.classList.contains('open');
  m.classList.toggle('open', open); m.inert = !open; b.setAttribute('aria-expanded', String(open));
  if (open) $('button', m).focus();
}
/** The library count rolls to its new value; the nav is redrawn once the count first becomes known. */
function setOwned(n) {
  const first = S.owned === null; S.owned = n;
  if (!S.me) return;
  const el = $('#lib-n');
  if (el && !first) rollText(el, n);
  else { const mid = $('#topbar .topmid'); if (mid) mid.replaceChildren(navEl()); }
}
/** Pages that do not load the store still show the number of owned packs. */
function loadOwnedCount() { api('/api/store').then(list => setOwned(list.filter(p => p.owned).length)).catch(() => {}); }
function updateBrandSparrow() {
  const p = $('#topbar .brand-bird'); if (!p) return;
  let st = 'idle';
  if (S.banner === 'network') st = 'offline'; else if (S.banner === 'session') st = 'attention';
  else if (S.me && !S.me.vocab_enabled) st = 'quiet';
  setSparrow(p, st);
}
async function signOut() {
  const b = $('#signout'); if (b) { b.disabled = true; b.textContent = 'Đang đăng xuất…'; }
  try { await api('/api/logout', { method: 'POST', quiet: true }); } catch (e) { /* the session ends on this page either way */ }
  flash('Đã đăng xuất');
  location.assign(PAGE.login);
}

/** Loads the session and draws the top bar. Resolves to the user, or to null when the visitor is sent to
    sign in. Other failures reject with {error}. */
async function boot(active) {
  S.active = active;
  S.me = null;
  let me;
  try { me = await api('/api/me'); } catch (e) { if (e.error === 'unauthorized') return null; throw e; }
  S.me = me;
  renderTopbar();
  showFlash();
  return me;
}

/* =====================================================================
   SHARED PIECES: greeting, info tip, empty and error states, pack header
   ===================================================================== */
/** A heading whose letters rise in one after another, once per page load. */
function letters(text, id = '') {
  return h('h1', { class: 'greet play', id: id || null, 'aria-label': text },
    [...text].map((c, i) => h('span', { class: 'ch', 'aria-hidden': 'true', style: { '--i': String(i) }, text: c === ' ' ? ' ' : c })));
}
function infoTip(text, id = '') { return h('button', { type: 'button', class: 'info', id: id || null, 'data-tip': text, 'aria-label': text, text: 'i' }); }
function emptyEl(state, title, line, action, labelled = false) {
  return h('div', { class: 'empty' }, sparrow(state, '', labelled), h('b', { text: title }), line ? h('span', { text: line }) : null, action || null);
}
function errorPanel(code, title, onRetry) {
  return h('div', { class: 'panel' }, emptyEl(code === 'network' ? 'offline' : 'attention', title, errText(code),
    h('button', { class: 'btn sm', type: 'button', text: 'Thử lại', on: { click: onRetry } })));
}
/** Directions of a pack: "EN → VI · JA" on screen, full language names for screen readers. */
function dirText(p) { return p.source_lang.toUpperCase() + ' → ' + p.target_langs.map(t => t.toUpperCase()).join(' · '); }
function dirSr(p) { return `${langName(p.source_lang)} sang ${p.target_langs.map(langName).join(', ')}`; }
/** Flag, name (links to the pack page) and direction: the head of a store card and a library card. */
function packHead(p, id, ...extra) {
  return h('div', { class: 'ph' }, h('span', { class: 'flag', 'aria-hidden': 'true', text: p.source_lang }),
    h('div', { class: 'sp' }, h('h4', { id }, h('a', { class: 'rowlink', href: packUrl(p.slug), text: p.name })),
      h('p', { class: 'langline', 'aria-hidden': 'true', text: dirText(p) }), h('span', { class: 'sr', text: dirSr(p) })), ...extra);
}
function skeletonCard() {
  return h('div', { class: 'pack', 'aria-busy': 'true' },
    h('div', { class: 'ph' }, h('div', { class: 'sk sk-flag' }), h('div', { class: 'sp' }, h('div', { class: 'sk l3 flush' }), h('div', { class: 'sk l4' }))), h('div', { class: 'sk l3' }));
}

/* =====================================================================
   KEYBOARD: menu, roving radio groups and tabs, Ctrl Z
   ===================================================================== */
document.addEventListener('click', e => { if (!e.target.closest('.user')) toggleMenu(false); });
document.addEventListener('keydown', e => {
  /* Arrow keys move inside radio groups and tab lists (roving tabindex). */
  const r = e.target.closest && e.target.closest('[role="radio"], [role="tab"]');
  if (r && ['ArrowRight', 'ArrowDown', 'ArrowLeft', 'ArrowUp'].includes(e.key)) {
    const all = $$(`[role="${r.getAttribute('role')}"]:not(:disabled)`, r.closest('[role="radiogroup"], [role="tablist"]')); const i = all.indexOf(r);
    const n = all[(i + (e.key === 'ArrowRight' || e.key === 'ArrowDown' ? 1 : -1) + all.length) % all.length];
    e.preventDefault(); n.click(); n.focus(); return;
  }
  if (e.key === 'Escape' && $('#umenu.open')) { toggleMenu(false); $('#menu-btn').focus(); return; }
  if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'z' && S.undo && !/INPUT|TEXTAREA/.test(e.target.tagName)) { e.preventDefault(); S.undo.fn(); }
});
