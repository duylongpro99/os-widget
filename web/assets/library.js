/* Thư viện (components 4 to 8 and 12): sending, interval, owned packs, recent and known words. */
'use strict';

const L = { state: 'loading', err: null, packs: null, recent: null, known: null, tab: 'recent', q: '', greet: greeting() };
const IV_MIN = 5, IV_MAX = 1440;
const ivFromPos = p => { const raw = IV_MIN * Math.pow(IV_MAX / IV_MIN, p / 100); const step = raw < 60 ? 5 : raw < 240 ? 15 : 30; return Math.min(IV_MAX, Math.max(IV_MIN, Math.round(raw / step) * step)); };
const posFromIv = m => Math.round(Math.log(m / IV_MIN) / Math.log(IV_MAX / IV_MIN) * 100);
function fmtIv(m) { if (m < 60) return m + ' phút'; const hr = Math.floor(m / 60), r = m % 60; return r ? `${hr} giờ ${r} phút` : `${hr} giờ`; }
const perDay = m => Math.max(1, Math.round(1440 / m));
const ivSay = m => (m >= 1440 ? '1 thẻ mỗi ngày' : `≈ ${perDay(m)} thẻ mỗi ngày`);
const ivValueText = m => `${fmtIv(m)}, khoảng ${perDay(m)} thẻ mỗi ngày`;

const ownedPacks = () => (L.packs || []).filter(p => p.owned);
const enabledPacks = () => ownedPacks().filter(p => p.enabled);
/** Items still waiting to be sent: every item of the enabled packs minus the known ones. */
function queueCount() {
  if (L.state !== 'ready') return 0;
  const on = new Set(enabledPacks().map(p => p.id));
  return Math.max(0, enabledPacks().reduce((n, p) => n + p.counts.total, 0) - L.known.filter(k => on.has(k.pack_id)).length);
}
const wkey = r => r.pack_id + '/' + r.word;
const rowIn = (slot, k) => $$(slot + ' li[data-id]').find(li => li.dataset.id === k);
const byTimeDesc = f => (a, b) => (toMs(b[f]) || 0) - (toMs(a[f]) || 0);
const inRecentWindow = r => { const t = toMs(r.sent_at); return !!t && Date.now() - t < 7 * 86400000; };

/* ---------- 12. stats row ---------- */
function queueTip() { const d = Math.ceil(queueCount() / perDay(S.me.interval_minutes)); return `Mục còn chờ gửi, đủ cho khoảng ${d > 365 ? 'hơn một năm' : num(d) + ' ngày'}.`; }
function statsKey() { return L.state !== 'ready' ? L.state : `${S.me.vocab_enabled}|${enabledPacks().length > 0}|${ownedPacks().length > 0}`; }
function statsEls() {
  if (L.state === 'error') return [h('span', { class: 'stat warn', text: 'Chưa tải được thư viện' })];
  if (L.state !== 'ready') return [h('span', { class: 'stat' }, h('span', { class: 'sk sk-stat' }))];
  if (!ownedPacks().length) return [h('span', { class: 'stat warn', text: 'Chưa có gói nào' })];
  const n = enabledPacks().length;
  const q = h('span', { class: 'stat', id: 'queue', tabindex: '0', 'data-tip': queueTip(), 'aria-label': 'Hàng chờ ' + num(queueCount()) + ' mục. ' + queueTip() },
    'Hàng chờ ', h('b', { id: 'queue-n', text: num(queueCount()) }));
  if (!S.me.vocab_enabled) return [h('span', { class: 'stat warn', text: 'Đang tạm dừng' }), q];
  if (!n) return [h('span', { class: 'stat warn', text: 'Chưa bật gói nào' }), q];
  return [h('span', { class: 'stat' }, h('b', { class: 'roll', id: 'st-day', text: String(perDay(S.me.interval_minutes)) }), 'thẻ mỗi ngày'),
    h('span', { class: 'stat' }, h('b', { class: 'roll', id: 'st-packs', text: String(n) }), 'gói đang bật'), q,
    h('span', { class: 'stat' }, h('b', { class: 'roll', id: 'st-known', text: String(L.known.length) }), 'đã thuộc')];
}
function refreshStats() {
  const el = $('#stats'); if (!el) return;
  if (el.dataset.k !== statsKey()) { el.replaceChildren(...statsEls()); el.dataset.k = statsKey(); return; }
  if (L.state !== 'ready') return;
  rollText($('#st-day'), perDay(S.me.interval_minutes)); rollText($('#st-packs'), enabledPacks().length); rollText($('#st-known'), L.known.length);
  const q = $('#queue-n'); if (q) countTo(q, queueCount());
  const qc = $('#queue'); if (qc) { qc.dataset.tip = queueTip(); qc.setAttribute('aria-label', 'Hàng chờ ' + num(queueCount()) + ' mục. ' + queueTip()); }
}
function libSparrowState() {
  if (L.state !== 'ready') return L.state === 'error' ? (L.err === 'network' ? 'offline' : 'attention') : 'idle';
  if (!S.me.vocab_enabled) return 'quiet';
  if (!enabledPacks().length) return 'attention';
  return 'idle';
}
function refreshLive({ lists = false } = {}) {
  refreshStats();
  setSparrow($('.hello-bird'), libSparrowState());
  const say = $('#iv-say'); if (say) say.textContent = ivSay(S.me.interval_minutes);
  if (lists) { drawRecent(); drawKnown(); }
  rollText($('#known-n'), L.known.length); rollText($('#recent-n'), L.recent.length);
  updateBrandSparrow();
}

/* ---------- 4. send switch ---------- */
function sendCard({ on, disabled = false }) {
  return h('div', { class: 'dock-card' }, h('div', { class: 'dl' }, h('span', { id: 'send-l', text: 'Gửi thẻ' }), saveEl('enabled')),
    h('div', { class: 'row nowrap' }, h('span', { class: 'state-word', id: 'send-d', text: on ? 'Đang bật' : 'Tạm dừng' }), h('span', { class: 'sp' }),
      h('label', { class: 'switch big' }, h('input', { type: 'checkbox', role: 'switch', checked: on, disabled, 'aria-labelledby': 'send-l', 'aria-describedby': 'send-d',
        on: { change: e => setSend(e.target.checked) } }), h('span', { class: 'track' }))));
}
function setSend(on) {
  const prev = S.me.vocab_enabled;
  const draw = v => { $('#send-slot').replaceChildren(sendCard({ on: v })); $('#send-slot input').focus(); refreshLive(); };
  commit({ key: 'enabled', apply: () => { S.me.vocab_enabled = on; draw(on); },
    revert: () => { S.me.vocab_enabled = prev; draw(prev); $('#send-slot .dock-card').classList.add('reverted'); },
    call: () => api('/api/me', { method: 'PATCH', body: { vocab_enabled: on } }) });
}

/* ---------- 5. interval ---------- */
function intervalBody(m, { disabled = false } = {}) {
  const PRESETS = [15, 30, 60, 120];
  const slider = h('input', { class: 'slider', type: 'range', min: '0', max: '100', step: '1', value: String(posFromIv(m)), 'aria-labelledby': 'iv-l', 'aria-valuetext': ivValueText(m), disabled,
    on: { input: e => setIv(ivFromPos(+e.target.value), { live: true }), change: e => setIv(ivFromPos(+e.target.value), { live: true }) } });
  const wrap = h('div', { class: 'slider-wrap', style: { '--f': String(posFromIv(m) / 100) } }, slider, h('span', { class: 'bubble', id: 'iv-bubble', 'aria-hidden': 'true', text: fmtIv(m) }));
  const numEl = h('span', { class: 'iv-num roll', id: 'iv-num', text: fmtIv(m) }); numEl.dataset.v = fmtIv(m);
  return [
    h('div', { class: 'dl' }, h('span', { id: 'iv-l', text: 'Nhịp gửi' }), saveEl('interval')),
    h('div', { class: 'iv-top' }, numEl, h('p', { class: 'iv-say', id: 'iv-say', 'aria-live': 'polite', text: ivSay(m) })),
    wrap,
    h('div', { class: 'ends', 'aria-hidden': 'true' }, h('span', { text: '5 phút' }), h('span', { text: '24 giờ' })),
    h('div', { class: 'chips', role: 'radiogroup', 'aria-label': 'Mốc gợi ý' }, PRESETS.map(v =>
      h('button', { class: 'chip', type: 'button', role: 'radio', 'aria-checked': String(v === m), tabindex: v === m || (!PRESETS.includes(m) && v === 15) ? '0' : '-1', 'data-v': String(v), disabled,
        text: fmtIv(v), on: { click: e => { setIv(v); e.currentTarget.focus(); } } })))
  ];
}
let ivSaveTimer = null, ivCommitted = null;
function setIv(m, { live = false } = {}) {
  if (ivCommitted === null) ivCommitted = S.me.interval_minutes;
  S.me.interval_minutes = m;
  const n = $('#iv-num'); if (live) { n.textContent = fmtIv(m); n.dataset.v = fmtIv(m); } else rollText(n, fmtIv(m));
  $('#iv-say').textContent = ivSay(m);
  const sl = $('#iv-slot .slider'); sl.setAttribute('aria-valuetext', ivValueText(m));
  if (!live) sl.value = posFromIv(m);
  $('#iv-slot .slider-wrap').style.setProperty('--f', (live ? +sl.value : posFromIv(m)) / 100);
  $('#iv-bubble').textContent = fmtIv(m);
  $$('#iv-slot .chip').forEach(c => { const on = +c.dataset.v === m; c.setAttribute('aria-checked', String(on)); });
  refreshLive();
  clearTimeout(ivSaveTimer);
  ivSaveTimer = setTimeout(() => {
    const prev = ivCommitted; ivCommitted = null; const val = S.me.interval_minutes;
    if (prev === val) return;
    commit({ key: 'interval', apply: () => {},
      revert: () => { S.me.interval_minutes = prev; $('#iv-slot').replaceChildren(...intervalBody(prev)); $('#iv-slot').classList.add('reverted'); refreshLive(); },
      call: () => api('/api/me', { method: 'PATCH', body: { interval_minutes: val } }) });
  }, live ? 450 : 0);
}

/* ---------- 6. owned pack card ---------- */
function packCard(p) {
  const id = 'pk-' + p.slug;
  const card = h('article', { class: 'pack spot lift' + (p.enabled ? ' on' : ''), 'aria-labelledby': id },
    packHead(p, id, h('label', { class: 'switch' }, h('input', { type: 'checkbox', role: 'switch', checked: p.enabled, 'aria-label': 'Gửi thẻ từ gói ' + p.name,
      on: { change: e => setPack(p, e.target.checked) } }), h('span', { class: 'track' }))),
    h('div', { class: 'row' }, h('span', { class: 'num', text: num(p.counts.total) }), h('span', { class: 'small mute', text: 'mục' }), h('span', { class: 'sp' }), h('span', { class: 'badge ok', text: 'Đã có' })),
    saveEl('pack:' + p.id));
  card.dataset.pack = p.id;
  return card;
}
const cardFor = id => $$('#packs-slot [data-pack]').find(c => c.dataset.pack === id);
function setPack(p, on) {
  const redraw = lit => {
    const card = cardFor(p.id); if (!card) return;
    const neu = packCard(p); card.replaceWith(neu);
    if (lit) neu.classList.add('lit');
    $('input', neu).focus();
    refreshLive();
  };
  commit({ key: 'pack:' + p.id,
    apply: () => { p.enabled = on; redraw(on); },
    revert: () => { p.enabled = !on; redraw(false); const c = cardFor(p.id); if (c) c.classList.add('reverted'); },
    call: () => api('/api/library/' + encodeURIComponent(p.id), { method: 'PUT', body: { enabled: on } }) });
}
function libPacks() {
  if (L.state === 'error') return listError();
  if (L.state !== 'ready') return h('div', { class: 'packs' }, [0, 1].map(i => h('div', { class: 'pk-w', style: { '--i': String(i) } }, skeletonCard())));
  const own = ownedPacks();
  if (!own.length) return h('div', { class: 'panel' }, emptyEl('attention', 'Chưa có gói nào', 'Lấy một gói ở Cửa hàng để Mac bắt đầu nhận thẻ.', h('a', { class: 'btn sm', href: PAGE.store, text: 'Tới Cửa hàng' })));
  return h('div', { class: 'packs', id: 'packs-slot' }, own.map((p, i) => h('div', { class: 'pk-w', style: { '--i': String(i) } }, packCard(p))));
}

/* ---------- 7 and 8. word rows ---------- */
function wordRow(r, kind) {
  const k = wkey(r), pack = (L.packs || []).find(p => p.id === r.pack_id), glossLang = pack && pack.target_langs[0];
  const btn = kind === 'recent'
    ? h('button', { class: 'iconbtn act', type: 'button', 'aria-label': `Đánh dấu ${r.word} là đã thuộc`, 'data-tip': 'Đã thuộc', on: { click: () => markKnown(k) } }, icon('check'))
    : h('button', { class: 'iconbtn act', type: 'button', 'aria-label': `Bỏ đánh dấu ${r.word}, đưa lại vào hàng chờ`, 'data-tip': 'Bỏ đánh dấu', on: { click: () => unmarkKnown(k) } }, icon('undo'));
  const li = h('li', { class: 'wrow spot' }, h('div', { class: 'w' }, h('b', { lang: r.source_lang, text: r.word }), h('span', { class: 'g', lang: glossLang || null, text: r.gloss || '' })),
    h('span', { class: 't', text: rel(kind === 'recent' ? r.sent_at : r.known_at) }), btn);
  li.dataset.id = k;
  return li;
}
function skeletonRows(n) {
  return h('div', { 'aria-busy': 'true', 'aria-label': 'Đang tải' }, Array.from({ length: n }, () => h('div', { class: 'wrow' }, h('div', { class: 'w' }, h('div', { class: 'sk l4 sk-line' }), h('div', { class: 'sk l3 flush' })))));
}
function listError() {
  return h('div', { class: 'panel' }, emptyEl(L.err === 'network' ? 'offline' : 'attention', 'Không tải được thư viện', errText(L.err),
    h('button', { class: 'btn sm', type: 'button', text: 'Thử lại', on: { click: () => (S.me ? loadLibrary() : initLibrary()) } })));
}
function recentList() {
  if (L.state === 'error') return emptyEl(L.err === 'network' ? 'offline' : 'attention', 'Không tải được thư viện', errText(L.err));
  if (L.state !== 'ready') return skeletonRows(4);
  if (!L.recent.length) return emptyEl('idle', 'Chưa có thẻ nào', 'Thẻ Mac nhận trong 7 ngày qua sẽ hiện ở đây.');
  return h('ul', { class: 'wlist', id: 'recent-list' }, L.recent.map(r => wordRow(r, 'recent')));
}
function knownList() {
  if (L.state === 'error') return emptyEl(L.err === 'network' ? 'offline' : 'attention', 'Không tải được thư viện', errText(L.err));
  if (L.state !== 'ready') return skeletonRows(3);
  if (!L.known.length) return emptyEl('idle', 'Chưa có từ nào', 'Từ đã thuộc sẽ không được gửi lại.');
  const q = fold(L.q.trim());
  const rows = q ? L.known.filter(r => fold(r.word + ' ' + (r.gloss || '')).includes(q)) : L.known;
  if (!rows.length) return emptyEl('unread', `Không có từ nào khớp “${L.q}”`);
  return h('ul', { class: 'wlist', id: 'known-list' }, rows.map(r => wordRow(r, 'known')));
}
const drawRecent = () => $('#recent-slot').replaceChildren(recentList());
const drawKnown = () => $('#known-slot').replaceChildren(knownList());

function setTab(tab) {
  L.tab = tab;
  $$('#s-words [role="tab"]').forEach(b => { const on = b.dataset.tab === tab; b.setAttribute('aria-selected', String(on)); b.tabIndex = on ? 0 : -1; });
  $('#recent-pane').hidden = tab !== 'recent'; $('#known-pane').hidden = tab !== 'known'; $('#known-search').hidden = tab !== 'known';
  const pane = $(tab === 'recent' ? '#recent-pane' : '#known-pane'); pane.classList.remove('pane-in'); void pane.offsetWidth; pane.classList.add('pane-in');
  positionSeg($('#s-words .seg'));
}

async function markKnown(k, { undoable = true } = {}) {
  const idx = L.recent.findIndex(r => wkey(r) === k); if (idx < 0) return;
  const entry = L.recent[idx], row = rowIn('#recent-slot', k);
  const nextRow = row && (row.nextElementSibling || row.previousElementSibling);
  const nextId = nextRow && nextRow.dataset.id;
  const ok = await commit({ key: 'known',
    apply: () => {
      L.recent.splice(idx, 1); L.known.unshift({ ...entry, known_at: Date.now() });
      if (L.q && !fold(entry.word).includes(fold(L.q))) { L.q = ''; $('#known-q').value = ''; }
      drawKnown();
      const target = L.tab === 'known' ? rowIn('#known-slot', k) : null;
      if (target) target.style.visibility = 'hidden';
      flyRow(row, target || $('#tab-known'), { shrink: !target }).then(() => { if (target) { target.style.visibility = ''; target.classList.add('arriving'); } });
      collapseRow(row).then(() => { drawRecent(); const f = nextId && rowIn('#recent-slot', nextId); (f ? $('button', f) : $('#tab-known')).focus(); });
      refreshLive();
    },
    revert: () => {
      L.known = L.known.filter(r => wkey(r) !== k); L.recent.splice(idx, 0, entry);
      refreshLive({ lists: true });
      const back = rowIn('#recent-slot', k); if (back) back.classList.add('arriving', 'reverted');
    },
    call: () => api('/api/known', { method: 'POST', body: { pack_id: entry.pack_id, word: entry.word } }) });
  if (ok && undoable) toast(`“${entry.word}” đã thuộc`, { undo: () => unmarkKnown(k, { undoable: false }) });
}
/** Unmarked words return to "Gần đây" when Mac received them in the last 7 days, else only to the queue. */
async function unmarkKnown(k, { undoable = true } = {}) {
  const idx = L.known.findIndex(r => wkey(r) === k); if (idx < 0) return;
  const entry = L.known[idx], row = rowIn('#known-slot', k), back = inRecentWindow(entry);
  const ok = await commit({ key: 'unknown',
    apply: () => {
      L.known.splice(idx, 1);
      if (back) {
        L.recent.push({ ...entry, known_at: null }); L.recent.sort(byTimeDesc('sent_at'));
        drawRecent();
        const target = L.tab === 'recent' ? rowIn('#recent-slot', k) : null; if (target) target.style.visibility = 'hidden';
        flyRow(row, target || $('#tab-recent'), { shrink: !target }).then(() => { if (target) { target.style.visibility = ''; target.classList.add('arriving'); } });
      } else flyRow(row, $('#queue'), { shrink: true });
      collapseRow(row).then(() => { drawKnown(); refreshLive(); });
      rollText($('#known-n'), L.known.length);
      const q = $('#queue-n'); if (q) countTo(q, queueCount());
    },
    revert: () => { L.known.splice(idx, 0, entry); L.recent = L.recent.filter(r => wkey(r) !== k); refreshLive({ lists: true }); },
    call: () => api(`/api/known/${encodeURIComponent(entry.pack_id)}/${encodeURIComponent(entry.word)}`, { method: 'DELETE' }) });
  if (ok && undoable) toast(`“${entry.word}” quay lại hàng chờ`, { undo: () => reKnow(entry) });
}
async function reKnow(entry) {
  const k = wkey(entry);
  await commit({ key: 'unknown',
    apply: () => { L.recent = L.recent.filter(r => wkey(r) !== k); L.known.push(entry); L.known.sort(byTimeDesc('known_at')); refreshLive({ lists: true }); const r = rowIn('#known-slot', k); if (r) r.classList.add('arriving'); },
    revert: () => { L.known = L.known.filter(r => wkey(r) !== k); if (inRecentWindow(entry)) { L.recent.push({ ...entry, known_at: null }); L.recent.sort(byTimeDesc('sent_at')); } refreshLive({ lists: true }); },
    call: () => api('/api/known', { method: 'POST', body: { pack_id: entry.pack_id, word: entry.word } }) });
}

/* ---------- page ---------- */
function renderLibrary() {
  const ready = L.state === 'ready', tab = L.tab;
  const stats = h('div', { class: 'stats', id: 'stats' }, statsEls()); stats.dataset.k = statsKey();
  const tabBtn = (key, label, count) => h('button', { type: 'button', role: 'tab', id: 'tab-' + key, 'aria-selected': String(tab === key), 'aria-controls': key + '-pane', tabindex: tab === key ? '0' : '-1', 'data-tab': key,
    on: { click: () => setTab(key) } }, label + ' ', h('span', { class: 'count-pill roll', id: key + '-n', text: ready ? String(count) : '' }));
  $('#app').replaceChildren(h('div', { class: 'wrap page me' },
    h('section', { class: 'scene hero', id: 's-lib', 'aria-labelledby': 'greet-h' },
      h('div', { class: 'hero-head', 'data-reveal': 'hero-head' }, sparrow(libSparrowState(), 'hello-bird track', true), h('div', {}, letters(L.greet, 'greet-h'), stats)),
      h('div', { class: 'grid2' },
        h('div', { 'data-reveal': 'dock-send', style: { '--i': '1' }, id: 'send-slot' }, ready ? sendCard({ on: S.me.vocab_enabled }) : sendCard({ on: false, disabled: true })),
        h('div', { class: 'dock-card', 'data-reveal': 'dock-iv', style: { '--i': '2' }, id: 'iv-slot' }, ready ? intervalBody(S.me.interval_minutes) : [h('div', { class: 'sk l2' }), h('div', { class: 'sk l3' })]))),
    h('section', { class: 'scene', id: 's-packs', 'aria-labelledby': 'packs-h' },
      h('div', { class: 'scene-head' }, h('h2', { id: 'packs-h', text: 'Gói của bạn' }), h('span', { class: 'sp' }), h('a', { class: 'btn ghost sm', href: PAGE.store }, icon('plus'), 'Thêm gói')),
      h('div', { id: 'lib-packs' }, libPacks())),
    h('section', { class: 'scene', id: 's-words', 'aria-labelledby': 'words-h' },
      h('div', { class: 'scene-head' }, h('h2', { id: 'words-h', text: 'Từ của bạn' }), saveEl('known'), saveEl('unknown')),
      h('div', { class: 'panel words' },
        h('div', { class: 'row mb-3' },
          h('div', { class: 'seg', role: 'tablist', 'aria-label': 'Danh sách từ' }, tabBtn('recent', 'Gần đây', ready ? L.recent.length : 0), tabBtn('known', 'Đã thuộc', ready ? L.known.length : 0), h('span', { class: 'ind', 'aria-hidden': 'true' })),
          h('span', { class: 'sp' }),
          h('div', { class: 'search', id: 'known-search', hidden: tab !== 'known' }, icon('search'),
            h('input', { class: 'input', type: 'search', id: 'known-q', placeholder: 'Tìm từ', 'aria-label': 'Tìm trong từ đã thuộc', value: L.q, disabled: !ready,
              on: { input: e => { L.q = e.target.value; drawKnown(); } } }))),
        h('div', { id: 'recent-pane', role: 'tabpanel', 'aria-labelledby': 'tab-recent', hidden: tab !== 'recent' }, h('div', { id: 'recent-slot' }, recentList())),
        h('div', { id: 'known-pane', role: 'tabpanel', 'aria-labelledby': 'tab-known', hidden: tab !== 'known' }, h('div', { id: 'known-slot' }, knownList()))))));
  updateBrandSparrow();
}
/** The server sends by the user's local day, so the library saves the browser's time zone when it differs. */
function syncTimezone() {
  let tz = null;
  try { tz = Intl.DateTimeFormat().resolvedOptions().timeZone; } catch (e) { return; }
  if (tz && tz !== S.me.timezone) api('/api/me', { method: 'PATCH', body: { timezone: tz } }).then(me => { if (me) S.me.timezone = me.timezone; }).catch(() => {});
}
/** The library reads the settings, the store (owned packs) and both word lists. */
async function loadLibrary() {
  L.state = 'loading'; L.err = null;
  renderLibrary();
  try {
    const [me, packs, recent, known] = await Promise.all([api('/api/me'), api('/api/store'), api('/api/words?filter=recent'), api('/api/words?filter=known')]);
    S.me = me; Object.assign(L, { packs, recent, known, state: 'ready' });
    setOwned(ownedPacks().length);
    syncTimezone();
  } catch (e) {
    if (e.error === 'unauthorized' && !S.me) return;
    L.state = 'error'; L.err = e.error;
  }
  renderLibrary();
}
async function initLibrary() {
  try { if (!(await boot('library'))) return; } catch (e) { L.state = 'error'; L.err = e.error; renderLibraryOffline(); return; }
  S.reload = loadLibrary;
  await loadLibrary();
}
/** Without a session (the first call failed) the page shows only the error and its "Thử lại". */
function renderLibraryOffline() { $('#app').replaceChildren(h('div', { class: 'wrap page' }, listError())); }
initLibrary();
