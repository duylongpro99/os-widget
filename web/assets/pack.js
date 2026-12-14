/* Trang gói (component 11): one published pack with samples, sources and the same action as its card. */
'use strict';

const PK = { pack: null, state: 'loading', err: null };
const slug = new URLSearchParams(location.search).get('slug') || '';
const SLUG_RE = /^[a-z0-9][a-z0-9-]{0,62}$/;

/** A stored entry without a kind is a word. */
function sampleRow(s, src) {
  const kind = s.kind || 'word';
  const tail = kind === 'word' && s.ipa
    ? h('span', { class: 't', lang: src === 'ja' ? 'ja' : 'en', text: s.ipa })
    : h('span', { class: 'badge', text: KIND[kind] || kind });
  const tr = s.translations && typeof s.translations === 'object' ? Object.entries(s.translations) : [];
  return h('li', { class: 'wrow' }, h('div', { class: 'w' }, h('b', { lang: src, text: s.word }),
    tr.map(([l, t]) => h('span', { class: 'g' }, h('abbr', { title: langName(l), text: l.toUpperCase() }), ' ', h('span', { lang: l, text: (t && t.gloss) || '' })))), tail);
}
/** Price, save label and action; the save label is left out while an error line is showing. */
function packActRow(p, { noSave = false } = {}) {
  return [priceEl(p, 'pk-price'), noSave ? null : saveEl('get:' + p.id), packActionEl(p, { sm: false, priceId: 'pk-price', onGet: () => getPack(p) })];
}
function getPack(p) {
  acquire(p, {
    fromEl: () => $('#pk-head'),
    redraw: (lit, err, retry) => {
      const act = $('#pk-act'); if (!act) return;
      act.replaceChildren(...packActRow(p, { noSave: !!err }).filter(Boolean));
      $('#pk-err').replaceChildren(err ? getErrEl(err, retry && 'get:' + p.id) : '');
      $('.btn', act).focus();
    }
  });
}
function packPage(p) {
  const samples = (Array.isArray(p.samples) ? p.samples : []).slice(0, 6), srcs = Array.isArray(p.sources) ? p.sources : [];
  const kinds = (p.counts && p.counts.kinds) || {};
  return [
    h('a', { href: PAGE.store, class: 'small row backlink' }, icon('back'), 'Cửa hàng'),
    h('section', { class: 'panel', 'aria-labelledby': 'pk-h' },
      h('div', { class: 'pk-head-row' },
        h('div', { class: 'row nowrap pk-head', id: 'pk-head' }, h('span', { class: 'flag', 'aria-hidden': 'true', text: p.source_lang }),
          h('div', {}, h('h1', { id: 'pk-h', class: 'pk-title', text: p.name }), h('p', { class: 'langline', 'aria-hidden': 'true', text: dirText(p) }), h('span', { class: 'sr', text: dirSr(p) }))),
        h('div', { class: 'row', id: 'pk-act' }, packActRow(p))),
      h('div', { id: 'pk-err' }),
      p.description ? h('p', { class: 'pk-desc', text: p.description }) : null,
      h('div', { class: 'stats' }, h('span', { class: 'stat' }, h('b', { text: num(p.counts.total) }), 'mục'),
        Object.entries(KIND).filter(([k]) => kinds[k]).map(([k, l]) => h('span', { class: 'stat' }, h('b', { text: num(kinds[k]) }), l.toLowerCase())))),
    h('div', { class: 'grid2 mt-4' },
      h('section', { class: 'panel', 'aria-labelledby': 'smp-h' }, h('header', {}, h('h3', { id: 'smp-h', text: 'Mục mẫu' })),
        samples.length ? h('ul', { class: 'wlist' }, samples.map(s => sampleRow(s, p.source_lang))) : emptyEl('idle', 'Chưa có mục mẫu')),
      h('section', { class: 'panel', 'aria-labelledby': 'src-h' }, h('header', {}, h('h3', { id: 'src-h', text: 'Nguồn và giấy phép' })),
        srcs.length
          ? h('ul', { class: 'small srclist' }, srcs.map(s => h('li', {}, h('b', { text: (s && s.name) || '' }), s && s.license ? ' · ' + s.license : '')))
          : h('p', { class: 'small mute', text: 'Chưa ghi nguồn.' })))
  ];
}
function notFound() {
  return h('div', { class: 'panel' }, emptyEl('attention', 'Không tìm thấy gói', 'Gói này chưa phát hành hoặc đường dẫn bị sai.',
    h('a', { class: 'btn sm', href: PAGE.store, text: 'Về Cửa hàng' }), true));
}
function renderPack() {
  let body;
  if (PK.state === 'ready') body = packPage(PK.pack);
  else if (PK.state === 'error') body = PK.err === 'not_found' ? notFound() : errorPanel(PK.err, 'Không tải được gói', () => (S.me ? loadPack() : initPack()));
  else body = h('div', { class: 'panel', 'aria-busy': 'true', 'aria-label': 'Đang tải gói' }, ['l1', 'l2', 'l3', 'l4'].map(c => h('div', { class: 'sk ' + c })));
  $('#app').replaceChildren(h('div', { class: 'wrap page' }, body));
  if (PK.state === 'ready') document.title = PK.pack.name + " · What's up";
}
async function loadPack() {
  PK.state = 'loading'; PK.err = null;
  renderPack();
  if (!SLUG_RE.test(slug)) { PK.state = 'error'; PK.err = 'not_found'; renderPack(); return; }
  try { PK.pack = await api('/api/store/' + encodeURIComponent(slug)); PK.state = 'ready'; } catch (e) {
    if (e.error === 'unauthorized' && !S.me) return;
    PK.state = 'error'; PK.err = e.error;
  }
  renderPack();
}
async function initPack() {
  try { if (!(await boot('store'))) return; } catch (e) { PK.state = 'error'; PK.err = e.error; renderPack(); return; }
  S.reload = loadPack;
  loadOwnedCount();
  await loadPack();
}
initPack();
