/* Quản trị (components 13 and 14): users and packs, with inline edits of a pack's description and price.
   Only the admin (the owner) gets data; anyone else sees the forbidden state. */
'use strict';

const A = {
  users: null, usersState: 'loading', usersErr: null, sort: { key: 'created_at', dir: 'desc' }, q: '',
  packs: null, packsState: 'loading', packsErr: null
};
const tabOf = () => (location.hash === '#packs' ? 'packs' : 'users');

function forbidden() {
  return h('div', { class: 'wrap page' }, h('div', { class: 'panel forbidden' }, sparrow('attention', '', true),
    h('h1', { class: 'mt-3', text: 'Không có quyền' }),
    h('p', { class: 'mute forbidden-line' }, 'Trang quản trị chỉ dành cho chủ dự án. Bạn đang đăng nhập bằng ', h('b', { text: S.me.email || '' }), '.'),
    h('a', { class: 'btn mt-4', href: PAGE.store, text: 'Về Cửa hàng' })));
}
function adminTabs(cur) {
  return h('nav', { class: 'tabs', 'aria-label': 'Quản trị' }, [['users', 'Người dùng', '#users'], ['packs', 'Gói', '#packs']].map(([k, l, href]) =>
    h('a', { href, 'aria-current': cur === k ? 'page' : null, text: l })));
}
function tableSkeleton(cols, rows = 4) {
  return h('div', { class: 'tbl-wrap', 'aria-busy': 'true', 'aria-label': 'Đang tải' }, h('table', { class: 'tbl' }, h('tbody', {},
    Array.from({ length: rows }, () => h('tr', {}, Array.from({ length: cols }, () => h('td', {}, h('div', { class: 'sk l3 flush' }))))))));
}
const showForbidden = () => $('#app').replaceChildren(forbidden());

/* ---------- 13. users ---------- */
const USER_COLS = [['email', 'Email'], ['created_at', 'Ngày tạo'], ['devices', 'Máy Mac', 'num'], ['packs', 'Gói đã có', 'num'], ['last_sent_at', 'Thẻ gần nhất']];
const sortVal = (u, k) => (k === 'created_at' || k === 'last_sent_at' ? toMs(u[k]) || 0 : k === 'email' ? String(u.email || '') : Number(u[k]) || 0);
function usersTable() {
  const f = fold(A.q.trim()), k = A.sort.key, dir = A.sort.dir === 'asc' ? 1 : -1;
  const rows = A.users.filter(u => !f || fold(u.email).includes(f))
    .sort((a, b) => { const va = sortVal(a, k), vb = sortVal(b, k); return (va > vb ? 1 : va < vb ? -1 : 0) * dir; });
  if (!rows.length) return h('div', { class: 'panel' }, emptyEl('unread', `Không có người dùng khớp “${A.q}”`, 'Tìm theo email, không phân biệt dấu.'));
  const label = USER_COLS.find(c => c[0] === k)[1];
  return h('div', { class: 'tbl-wrap' }, h('table', { class: 'tbl cards' },
    h('caption', { class: 'sr', text: `Người dùng, sắp theo ${label} ${A.sort.dir === 'asc' ? 'tăng dần' : 'giảm dần'}` }),
    h('thead', {}, h('tr', {}, USER_COLS.map(([key, l, c]) => h('th', { class: c || null, 'aria-sort': key === k ? (A.sort.dir === 'asc' ? 'ascending' : 'descending') : 'none' },
      h('button', { type: 'button', 'data-k': key, text: l, on: { click: () => sortBy(key) } }))))),
    h('tbody', {}, rows.map(u => h('tr', {},
      h('td', { 'data-label': 'Email' }, h('b', { text: u.email || '' }), u.is_owner ? [' ', h('span', { class: 'badge', text: 'admin' })] : null),
      h('td', { 'data-label': 'Ngày tạo', text: u.created_at ? dmy(u.created_at) : '' }),
      h('td', { 'data-label': 'Máy Mac', class: 'num', text: num(u.devices || 0) }),
      h('td', { 'data-label': 'Gói đã có', class: 'num' }, u.packs ? num(u.packs) : h('span', { class: 'mute', text: 'Chưa có' })),
      h('td', { 'data-label': 'Thẻ gần nhất', text: rel(u.last_sent_at) }))))));
}
function drawUsersTable() { const t = $('#users-table'); if (t) t.replaceChildren(usersTable()); }
function sortBy(k) {
  const s = A.sort; A.sort = { key: k, dir: s.key === k && s.dir === 'asc' ? 'desc' : 'asc' };
  drawUsersTable();
  const b = $$('#users-table th button').find(x => x.dataset.k === k); if (b) b.focus();
}
function usersBody() {
  const ready = A.usersState === 'ready';
  const top = h('div', { class: 'row mb-3' },
    h('div', { class: 'search users-search' }, icon('search'), h('input', { class: 'input', type: 'search', 'aria-label': 'Tìm người dùng theo email', placeholder: 'Tìm theo email', value: A.q, disabled: !ready,
      on: { input: e => { A.q = e.target.value; drawUsersTable(); } } })),
    h('label', { class: 'sortbar row small' }, 'Sắp theo ', h('select', { class: 'input sort-select', on: { change: e => { A.sort = { key: e.target.value, dir: e.target.value === 'email' ? 'asc' : 'desc' }; drawUsersTable(); } } },
      USER_COLS.map(([k, l]) => h('option', { value: k, selected: A.sort.key === k, text: l })))),
    h('span', { class: 'sp' }), h('span', { class: 'small mute', text: A.users ? A.users.length + ' người dùng' : '' }));
  if (A.usersState === 'loading') return [top, tableSkeleton(5)];
  if (A.usersState === 'error') return [top, errorPanel(A.usersErr, 'Không tải được dữ liệu', loadUsers)];
  if (!A.users.length) return [top, h('div', { class: 'panel' }, emptyEl('idle', 'Chưa có người dùng nào', 'Tài khoản được tạo từ app Mac.'))];
  return [top, h('div', { id: 'users-table' }, usersTable())];
}
async function loadUsers() {
  A.usersState = 'loading'; drawBody();
  try { A.users = await api('/api/admin/users'); A.usersState = 'ready'; } catch (e) {
    if (e.error === 'forbidden') { showForbidden(); return; }
    A.usersState = 'error'; A.usersErr = e.error;
  }
  if (tabOf() === 'users') drawBody();
}

/* ---------- 14. packs table with inline edits ---------- */
const statusBadge = s => (s === 'published' ? h('span', { class: 'badge ok', text: 'Phát hành' }) : h('span', { class: 'badge draft', text: 'Nháp' }));
const priceHint = v => (v > 0 ? `${num(v)} ₫, hiện “Sắp mở bán”` : 'Hiện “Miễn phí”');
const packTotal = p => (p.counts && p.counts.words && Number(p.counts.words.total)) || 0;
function descCell(p) {
  return h('div', { class: 'stack gap-1' },
    h('textarea', { class: 'input cell', rows: '2', maxlength: '400', 'aria-label': 'Mô tả gói ' + p.name, placeholder: 'Một hai câu cho trang gói', text: p.description || '',
      on: { change: e => editPack(e.target, p, 'description') } }),
    saveEl('desc:' + p.slug));
}
function priceCell(p) {
  const hid = 'ph-' + p.slug;
  return h('div', { class: 'stack gap-1' },
    h('div', { class: 'row nowrap' }, h('input', { class: 'input cell', type: 'number', min: '0', step: '1000', inputmode: 'numeric', value: String(p.price_vnd ?? 0),
      'aria-label': `Giá gói ${p.name}, đồng`, 'aria-describedby': hid, on: { change: e => editPack(e.target, p, 'price_vnd') } }), h('span', { class: 'small mute', 'aria-hidden': 'true', text: '₫' })),
    h('span', { class: 'xs mute', id: hid, text: priceHint(p.price_vnd || 0) }),
    saveEl('price:' + p.slug));
}
function packsTable() {
  return h('div', { class: 'tbl-wrap' }, h('table', { class: 'tbl cards' }, h('caption', { class: 'sr', text: 'Gói ngôn ngữ' }),
    h('thead', {}, h('tr', {}, ['Tên', 'Trạng thái', 'Gốc → đích'].map(t => h('th', { text: t })), h('th', { class: 'num', text: 'Số mục' }), h('th', { text: 'Mô tả' }), h('th', { text: 'Giá' }))),
    h('tbody', {}, A.packs.map(p => h('tr', {},
      h('td', { 'data-label': 'Tên' }, h('b', { text: p.name })), h('td', { 'data-label': 'Trạng thái' }, statusBadge(p.status)),
      h('td', { 'data-label': 'Gốc → đích', text: dirText(p) }), h('td', { 'data-label': 'Số mục', class: 'num', text: num(packTotal(p)) }),
      h('td', { 'data-label': 'Mô tả' }, descCell(p)), h('td', { 'data-label': 'Giá' }, priceCell(p)))))));
}
function packsBody() {
  const top = h('p', { class: 'row small mute mb-3' }, h('span', { text: A.packs ? A.packs.length + ' gói' : '' }),
    infoTip('Rời ô là lưu. Giá 0 hiện “Miễn phí”; giá lớn hơn 0 hiện giá và “Sắp mở bán”.'));
  if (A.packsState === 'loading') return [top, tableSkeleton(6, 3)];
  if (A.packsState === 'error') return [top, errorPanel(A.packsErr, 'Không tải được dữ liệu', loadPacks)];
  if (!A.packs.length) return [top, h('div', { class: 'panel' }, emptyEl('idle', 'Chưa có gói nào', 'Nhập gói bằng CLI, gói sẽ hiện ở đây.'))];
  return [top, packsTable()];
}
async function loadPacks() {
  A.packsState = 'loading'; drawBody();
  try { A.packs = await api('/api/admin/packs'); A.packsState = 'ready'; } catch (e) {
    if (e.error === 'forbidden') { showForbidden(); return; }
    A.packsState = 'error'; A.packsErr = e.error;
  }
  if (tabOf() === 'packs') drawBody();
}
/** Inline edit of a description or a price: saved when the field is left, with the three save states.
    A price that is not a whole number from 0 is flagged under the field and never sent. */
function editPack(el, p, field) {
  const hint = field === 'price_vnd' ? $('#' + CSS.escape(el.getAttribute('aria-describedby'))) : null;
  let val = el.value;
  if (field === 'price_vnd') {
    val = Number(el.value);
    const bad = el.value.trim() === '' || !Number.isInteger(val) || val < 0 || val > 2147483647;
    if (bad) el.setAttribute('aria-invalid', 'true'); else el.removeAttribute('aria-invalid');
    hint.classList.toggle('mute', !bad); hint.classList.toggle('err-text', bad);
    hint.textContent = bad ? 'Giá là số nguyên từ 0.' : priceHint(val);
    if (bad) return;
  } else val = val.trim();
  const prev = p[field]; if (prev === val) return;
  const show = v => { el.value = v; if (hint) hint.textContent = priceHint(v); };
  commit({ key: (field === 'price_vnd' ? 'price:' : 'desc:') + p.slug,
    apply: () => { p[field] = val; },
    revert: e => {
      p[field] = prev; show(prev); el.classList.remove('reverted'); void el.offsetWidth; el.classList.add('reverted');
      if (e.error === 'forbidden') showForbidden();
    },
    call: () => api('/api/admin/packs/' + encodeURIComponent(p.slug), { method: 'PATCH', body: { [field]: val } }) });
}

/* ---------- page ---------- */
function drawBody() {
  const body = $('#admin-body'); if (!body) return;
  body.replaceChildren(...(tabOf() === 'packs' ? packsBody() : usersBody()));
}
function renderShell() {
  $('#app').replaceChildren(h('div', { class: 'wrap page' }, h('h1', { class: 'mb-3', text: 'Quản trị' }), adminTabs(tabOf()), h('div', { id: 'admin-body' })));
}
function showTab() {
  if (!$('#admin-body')) return;
  $$('.tabs a').forEach(a => { if (a.getAttribute('href') === '#' + tabOf()) a.setAttribute('aria-current', 'page'); else a.removeAttribute('aria-current'); });
  if (tabOf() === 'packs') { if (A.packs) drawBody(); else loadPacks(); }
  else if (A.users) drawBody(); else loadUsers();
}
async function initAdmin() {
  let me;
  try { me = await boot('admin'); } catch (e) {
    $('#app').replaceChildren(h('div', { class: 'wrap page' }, errorPanel(e.error, 'Không tải được dữ liệu', initAdmin)));
    return;
  }
  if (!me) return;
  loadOwnedCount();
  if (!me.is_admin) { showForbidden(); return; }
  S.reload = () => { A.users = null; A.packs = null; showTab(); };
  renderShell();
  showTab();
}
addEventListener('hashchange', showTab);
initAdmin();
