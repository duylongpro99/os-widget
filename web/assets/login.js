/* Đăng nhập (component 1): gmail address and the six-digit code shown by the Mac app. */
'use strict';

const GMAIL = /^[a-z0-9._%+-]+@gmail\.com$/;
const LG = { busy: false };
/** Where to go after signing in: a path on this site from ?next=, else the store. */
function nextPath() {
  const n = new URLSearchParams(location.search).get('next') || '';
  if (!n.startsWith('/') || n.startsWith('//') || n.includes('\\') || n.startsWith(PAGE.login)) return PAGE.store;
  return n;
}
const codeInputs = () => $$('#login-form .code input');
const BTN_SPIN = () => h('span', { class: 'save btn-spin', 'data-s': 'saving' }, h('span', { class: 'spin', 'aria-hidden': 'true' }));

/** Draws the form. `error` is an API error code shown in the form; `emailErr` flags a non-gmail address. */
function loginForm({ email = '', code = '', error = null, emailErr = false } = {}) {
  const busy = LG.busy, retry = error === 'network' || error === 'server_error';
  const emailIn = h('input', { class: 'input', type: 'email', name: 'email', id: 'login-email', autocomplete: 'email', placeholder: 'ban@gmail.com', value: email, disabled: busy,
    'aria-invalid': emailErr ? 'true' : null, 'aria-describedby': emailErr ? 'email-err' : null });
  const boxes = h('div', { class: 'code', role: 'group', 'aria-labelledby': 'code-l' }, Array.from({ length: 6 }, (_, i) =>
    h('input', { type: 'text', inputmode: 'numeric', autocomplete: i === 0 ? 'one-time-code' : 'off', 'data-i': String(i), 'aria-label': `Số thứ ${i + 1} trên 6`,
      value: code[i] || '', disabled: busy, 'aria-invalid': error === 'invalid_code' ? 'true' : null,
      on: { input: onCodeInput, keydown: onCodeKey, paste: onCodePaste } })));
  return h('form', { class: 'panel stack', id: 'login-form', novalidate: true, 'aria-label': 'Đăng nhập', on: { submit: e => { e.preventDefault(); submitLogin(); } } },
    h('label', { class: 'field' }, h('span', { text: 'Email' }), emailIn),
    emailErr ? h('p', { class: 'errline', id: 'email-err', role: 'alert', text: 'Email phải là một địa chỉ gmail.' }) : null,
    h('div', { class: 'field' }, h('span', { id: 'code-l', text: 'Mã đăng nhập' }), boxes),
    h('p', { class: 'row small mute' }, 'Mở What\'s up trên Mac → Mã đăng nhập web ', infoTip('Mã có 6 số, dùng một lần trong 5 phút. Nhập sai 5 lần thì lấy mã mới trên Mac.')),
    error ? h('div', { class: 'errline', role: 'alert' }, h('span', { text: error === 'invalid_code' ? ERR.invalid_code : errText(error) }),
      retry ? h('button', { class: 'btn sm ghost', type: 'submit', text: 'Thử lại' }) : null) : null,
    h('button', { class: 'btn', type: 'submit', 'data-magnetic': true, disabled: busy }, busy ? [BTN_SPIN(), 'Đang kiểm tra…'] : 'Đăng nhập'));
}
function drawLogin(o) { $('#login-slot').replaceChildren(loginForm(o)); }

/** Spread digits over the boxes from `from`; a full paste always starts at the first box. */
function fillCode(from, digits) {
  const ins = codeInputs(); if (!ins.length) return;
  let i = digits.length >= 6 ? 0 : from;
  for (const d of digits) { if (i > 5) break; ins[i++].value = d; }
  ins.forEach(x => x.removeAttribute('aria-invalid'));
  if (ins.every(x => x.value)) { ins[5].focus(); submitLogin(); return; }
  const next = ins[Math.min(i, 5)].value ? ins.find(x => !x.value) : ins[Math.min(i, 5)];
  next.focus();
}
function onCodeInput(e) { const d = e.target.value.replace(/\D/g, ''); e.target.value = ''; if (d) fillCode(+e.target.dataset.i, d.slice(0, 6)); }
function onCodePaste(e) {
  e.preventDefault();
  const d = ((e.clipboardData && e.clipboardData.getData('text')) || '').replace(/\D/g, '').slice(0, 6);
  if (d) fillCode(+e.target.dataset.i, d);
}
/* Backspace on an empty box clears the one before; arrows move between boxes. */
function onCodeKey(e) {
  const ins = codeInputs(), i = +e.target.dataset.i;
  if (e.key === 'Backspace' && !e.target.value && i > 0) { e.preventDefault(); ins[i - 1].value = ''; ins[i - 1].focus(); }
  else if (e.key === 'ArrowLeft' && i > 0) { e.preventDefault(); ins[i - 1].focus(); }
  else if (e.key === 'ArrowRight' && i < 5) { e.preventDefault(); ins[i + 1].focus(); }
}

async function submitLogin() {
  const f = $('#login-form'); if (!f || LG.busy) return;
  const email = f.email.value.trim().toLowerCase(), code = codeInputs().map(i => i.value).join('');
  if (!GMAIL.test(email)) { drawLogin({ email, code, emailErr: true }); $('#login-email').focus(); return; }
  if (!/^\d{6}$/.test(code)) { (codeInputs().find(i => !i.value) || codeInputs()[0]).focus(); return; }
  LG.busy = true; drawLogin({ email, code });
  try {
    /* quiet: a sign-in error belongs to the form, not to the page banner. */
    await api('/api/login', { method: 'POST', body: { email, code }, quiet: true });
    setSparrow($('.login-bird'), 'new');
    flash('Đã đăng nhập bằng ' + email);
    await sleep(reduced() ? 200 : 600);
    location.assign(nextPath());
  } catch (e) {
    const err = e.error === 'invalid_body' ? 'invalid_code' : e.error || 'server_error';
    const keep = err === 'network' || err === 'server_error';
    LG.busy = false;
    drawLogin({ email, code: keep ? code : '', error: err });
    setSparrow($('.login-bird'), err === 'network' ? 'offline' : 'attention');
    const box = $('#login-form .code');
    if (err === 'invalid_code' && !reduced()) { box.classList.add('shake'); setTimeout(() => box.classList.remove('shake'), 460); }
    (keep ? $('#login-form [type="submit"]') : codeInputs()[0]).focus();
  }
}

function initLogin() {
  $('#app').replaceChildren(h('div', { class: 'login' }, h('div', { class: 'login-card', 'data-reveal': 'login' },
    sparrow('idle', 'login-bird track', true), letters(greeting()),
    h('p', { class: 'mute', text: 'Thẻ từ vựng cho Mac của bạn.' }),
    h('div', { id: 'login-slot', class: 'full' }, loginForm()))));
  showFlash();
}
initLogin();
