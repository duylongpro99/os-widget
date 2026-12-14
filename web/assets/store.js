/* Cửa hàng (components 9 and 10), plus the price, action and "Lấy gói" pieces the pack page reuses. */
'use strict';

const KIND = { word: 'Từ', phrase: 'Cụm từ', idiom: 'Thành ngữ', collocation: 'Kết hợp từ' };
/** Directions a pack covers: one per target language, "en>vi". */
const packDirs = p => p.target_langs.map(t => p.source_lang + '>' + t);
const dirLabel = d => d.split('>').map(c => c.toUpperCase()).join(' → ');
const dirSrLabel = d => { const [a, b] = d.split('>'); return `${langName(a)} sang ${langName(b)}`; };
const storeDirs = list => [...new Set(list.flatMap(packDirs))].sort();

function kindsEl(kinds) {
  return h('div', { class: 'counts' }, Object.entries(KIND).filter(([k]) => kinds && kinds[k]).map(([k, l]) => h('span', { class: 'c' }, l + ' ', h('b', { text: num(kinds[k]) }))));
}
function priceEl(p, id) { return p.price_vnd > 0 ? h('b', { class: 'round', id, text: num(p.price_vnd) + ' ₫' }) : h('span', { class: 'badge ok', text: 'Miễn phí' }); }
/** One action per pack: "Lấy gói" (free), "Đã có" (link to the library) or "Sắp mở bán" (priced, disabled). */
function packActionEl(p, { sm = true, priceId = '', onGet } = {}) {
  const size = sm ? ' sm' : '';
  if (p.owned) return h('a', { class: 'btn ghost' + size, href: PAGE.library }, icon('check'), 'Đã có');
  if (p.price_vnd > 0) return h('button', { class: 'btn' + size, type: 'button', disabled: true, 'aria-describedby': priceId || null, text: 'Sắp mở bán' });
  return h('button', { class: 'btn' + size, type: 'button', 'data-magnetic': true, on: { click: onGet } }, icon('plus'), 'Lấy gói');
}
/** A failed "Lấy gói" says it once, in the error line; "Thử lại" is there unless the pack is not for sale. */
function getErrEl(msg, retryKey) {
  return h('div', { class: 'errline', role: 'alert' }, h('span', { text: msg }),
    retryKey ? h('button', { class: 'btn sm ghost', type: 'button', text: 'Thử lại', on: { click: () => { const x = S.saves[retryKey]; if (x && x.retry) x.retry(); } } }) : null);
}

/** "Lấy gói": the pack turns owned at once, its header flies into "Thư viện" and Sẻ shows something new.
    `redraw(lit, errorText, retry)` draws the page's view of the pack; `fromEl` is what flies. */
function acquire(p, { fromEl, redraw }) {
  if (p.owned) return;
  const set = v => { p.owned = v; p.enabled = v; };
  commit({ key: 'get:' + p.id,
    apply: () => {
      flyRow(fromEl(), $('#nav-library'), { shrink: true }).then(() => setSparrow($('#topbar .brand-bird'), 'new'));
      set(true); redraw(true); if (S.owned !== null) setOwned(S.owned + 1);
    },
    revert: e => {
      const nfs = e.error === 'not_for_sale';
      set(false); redraw(false, nfs ? ERR.not_for_sale : 'Chưa lấy được gói: ' + errText(e.error), !nfs);
      if (S.owned !== null) setOwned(S.owned - 1);
      updateBrandSparrow();
    },
    call: () => api('/api/library/' + encodeURIComponent(p.id), { method: 'POST' }),
    done: () => toast(`Đã thêm “${p.name}” vào Thư viện`) });
}

/* =====================================================================
   STORE PAGE
   ===================================================================== */
const ST = { list: null, state: 'loading', err: null, dir: 'all' };

function storeCard(p, { error = null, retry = false } = {}) {
  const id = 'st-' + p.slug, pid = 'pr-' + id;
  const card = h('article', { class: 'pack spot lift' + (p.owned ? ' on' : ''), 'aria-labelledby': id });
  card.dataset.pack = p.id;
  const onGet = () => acquire(p, {
    fromEl: () => $('.ph', card.isConnected ? card : storeCardFor(p.id)),
    redraw: (lit, err, rt) => {
      const cur = storeCardFor(p.id); if (!cur) return;
      const neu = storeCard(p, { error: err, retry: rt }); cur.replaceWith(neu);
      if (lit) neu.classList.add('lit');
      $('.foot .btn', neu).focus();
    }
  });
  append(card, [
    packHead(p, id),
    h('div', { class: 'row' }, h('span', { class: 'num', text: num(p.counts.total) }), h('span', { class: 'small mute', text: 'mục' }), h('span', { class: 'sp' }), error ? null : saveEl('get:' + p.id)),
    kindsEl(p.counts.kinds),
    h('div', { class: 'row foot' }, priceEl(p, pid), h('span', { class: 'sp' }), packActionEl(p, { priceId: pid, onGet })),
    error ? getErrEl(error, retry && 'get:' + p.id) : null
  ]);
  return card;
}
const storeCardFor = id => $$('#store-grid [data-pack]').find(c => c.dataset.pack === id);

function dirChips(dirs) {
  const all = [['all', 'Tất cả'], ...dirs.map(d => [d, dirLabel(d)])];
  return h('div', { class: 'chips', role: 'radiogroup', 'aria-label': 'Lọc theo hướng' }, all.map(([v, l]) =>
    h('button', { class: 'chip', type: 'button', role: 'radio', 'aria-checked': String(v === ST.dir), tabindex: v === ST.dir ? '0' : '-1', 'data-v': v,
      'aria-label': v === 'all' ? null : dirSrLabel(v), text: l, on: { click: () => setDir(v) } })));
}
function storeBody() {
  if (ST.state === 'error') return errorPanel(ST.err, 'Không tải được cửa hàng', () => (S.me ? loadStore() : initStore()));
  if (ST.state !== 'ready') return h('div', { class: 'packs', 'aria-busy': 'true', 'aria-label': 'Đang tải' }, [0, 1, 2].map(skeletonCard));
  if (!ST.list.length) return h('div', { class: 'panel' }, emptyEl('idle', 'Chưa có gói nào được phát hành', 'Gói mới sẽ hiện ở đây.'));
  const list = ST.dir === 'all' ? ST.list : ST.list.filter(p => packDirs(p).includes(ST.dir));
  return h('div', { class: 'packs', id: 'store-grid' }, list.map(p => storeCard(p)));
}
function renderStore() {
  const bird = ST.state === 'error' ? (ST.err === 'network' ? 'offline' : 'attention') : 'idle';
  $('#app').replaceChildren(h('div', { class: 'wrap page' },
    h('header', { class: 'hero-head', 'data-reveal': 'store-head' }, sparrow(bird, 'hello-bird track', true),
      h('div', { class: 'stack gap-3' }, h('h1', { text: 'Cửa hàng' }), h('div', { id: 'dir-slot' }, ST.state === 'ready' && ST.list.length ? dirChips(storeDirs(ST.list)) : null))),
    h('div', { id: 'store-body' }, storeBody())));
}
function setDir(v) {
  ST.dir = v;
  $$('#dir-slot [role="radio"]').forEach(b => { const on = b.dataset.v === v; b.setAttribute('aria-checked', String(on)); b.tabIndex = on ? 0 : -1; });
  $('#store-body').replaceChildren(storeBody());
}
async function loadStore() {
  ST.state = 'loading'; ST.err = null;
  renderStore();
  try {
    ST.list = await api('/api/store'); ST.state = 'ready';
    setOwned(ST.list.filter(p => p.owned).length);
  } catch (e) {
    if (e.error === 'unauthorized' && !S.me) return;
    ST.state = 'error'; ST.err = e.error;
  }
  renderStore();
}
async function initStore() {
  try { if (!(await boot('store'))) return; } catch (e) { ST.state = 'error'; ST.err = e.error; renderStore(); return; }
  S.reload = loadStore;
  await loadStore();
}
if (document.body.dataset.page === 'store') initStore();
