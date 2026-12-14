/* What's up web app: appearance (palette by time slot, light/dark, Reduce Motion), Sẻ and the motion layer.
   Loaded first and synchronously, so the palette and the theme are set before the first paint.
   Guide: docs/web-design-system.md (sections 5 and 8). */
'use strict';

/* =====================================================================
   DOM HELPERS: every page renders with these; server data only ever goes in as text.
   ===================================================================== */
const $ = (s, r = document) => r.querySelector(s);
const $$ = (s, r = document) => [...r.querySelectorAll(s)];
/** h('a', {class: 'x', href: '/', text: 'Hi', on: {click: fn}}, child, 'text', [more]) builds an element.
    Strings become text nodes; null, undefined and false are skipped. */
function h(tag, props = {}, ...kids) {
  const el = /^(svg|path|circle|g|rect|mask|defs)$/.test(tag) ? document.createElementNS('http://www.w3.org/2000/svg', tag) : document.createElement(tag);
  for (const [k, v] of Object.entries(props || {})) {
    if (v === null || v === undefined || v === false) continue;
    if (k === 'class') el.setAttribute('class', v);
    else if (k === 'text') el.textContent = v;
    else if (k === 'on') for (const [ev, fn] of Object.entries(v)) el.addEventListener(ev, fn);
    else if (k === 'dataset') Object.assign(el.dataset, v);
    else if (k === 'style') for (const [p, sv] of Object.entries(v)) el.style.setProperty(p, sv);
    else if (k in el && typeof v !== 'string' && k !== 'list') el[k] = v;
    else el.setAttribute(k, String(v));
  }
  append(el, kids);
  return el;
}
function append(el, kids) {
  for (const k of kids.flat(Infinity)) {
    if (k === null || k === undefined || k === false) continue;
    el.append(k instanceof Node ? k : document.createTextNode(String(k)));
  }
  return el;
}
/** Static markup that ships with the app (icons, Sẻ), never server data. */
function fromStatic(markup) { const t = document.createElement('template'); t.innerHTML = markup.trim(); return t.content.firstElementChild; }
const reduced = () => document.documentElement.classList.contains('rm');
const sleep = ms => new Promise(r => setTimeout(r, ms));
const num = n => Number(n).toLocaleString('vi-VN');

const ICONS = {
  check: '<svg class="ico" viewBox="0 0 24 24" width="14" height="14" aria-hidden="true"><path d="M5 12.5l4.5 4.5L19 7.5"/></svg>',
  undo: '<svg class="ico" viewBox="0 0 24 24" aria-hidden="true"><path d="M9 14L4 9l5-5"/><path d="M4 9h10a6 6 0 0 1 0 12h-3"/></svg>',
  search: '<svg class="ico" viewBox="0 0 24 24" aria-hidden="true"><circle cx="11" cy="11" r="6.5"/><path d="M16 16l4 4"/></svg>',
  plus: '<svg class="ico" viewBox="0 0 24 24" aria-hidden="true"><path d="M12 5v14M5 12h14"/></svg>',
  back: '<svg class="ico" viewBox="0 0 24 24" aria-hidden="true"><path d="M15 5l-7 7 7 7"/></svg>'
};
const icon = name => fromStatic(ICONS[name]);

/* =====================================================================
   PALETTE: same rule as PaletteSchedule.swift (SplitMix64 shuffle seeded by the local date,
   slots start at 05, 09, 13, 17, 20; before 05 is the previous day's evening slot).
   ===================================================================== */
const PALETTES = ['mist', 'matcha', 'ocean', 'dusty', 'lavender'];
const SLOT_START = [5, 9, 13, 17, 20];
function paletteOrder(date) {
  const seed = date.getFullYear() * 10000 + (date.getMonth() + 1) * 100 + date.getDate();
  const MASK = (1n << 64n) - 1n; let s = BigInt.asUintN(64, BigInt(seed));
  const next = () => { s = (s + 0x9E3779B97F4A7C15n) & MASK; let z = s; z = ((z ^ (z >> 30n)) * 0xBF58476D1CE4E5B9n) & MASK; z = ((z ^ (z >> 27n)) * 0x94D049BB133111EBn) & MASK; return z ^ (z >> 31n); };
  const a = PALETTES.slice();
  for (let i = a.length - 1; i > 0; i--) { const j = Number(next() % BigInt(i + 1)); [a[i], a[j]] = [a[j], a[i]]; }
  return a;
}
function slotOf(date) { const h = date.getHours(); return h < 5 ? 4 : SLOT_START.filter(x => x <= h).length - 1; }
function paletteAt(date) {
  if (date.getHours() < 5) { const prev = new Date(date); prev.setDate(prev.getDate() - 1); return paletteOrder(prev)[4]; }
  return paletteOrder(date)[slotOf(date)];
}

/* APPEARANCE: palette of the current slot, light/dark and Reduce Motion, all from the system. */
const mqDark = matchMedia('(prefers-color-scheme: dark)');
const mqRM = matchMedia('(prefers-reduced-motion: reduce)');
function applyAppearance() {
  const html = document.documentElement, pal = paletteAt(new Date());
  PALETTES.forEach(p => html.classList.toggle('pal-' + p, p === pal));
  html.classList.toggle('dark', mqDark.matches);
  html.classList.toggle('rm', mqRM.matches);
}
mqDark.addEventListener('change', applyAppearance);
mqRM.addEventListener('change', applyAppearance);
setInterval(applyAppearance, 30000);
applyAppearance();

/* =====================================================================
   SẺ: one SVG, six states. setSparrow runs exactly one short animation per change.
   ===================================================================== */
let birdSeq = 0;
const SPARROW_LABEL = { idle: 'Sẻ đang chờ', new: 'Sẻ: có tin mới', unread: 'Sẻ: còn chưa đọc', quiet: 'Sẻ: đang yên lặng', offline: 'Sẻ: mất kết nối', attention: 'Sẻ: cần xử lý' };
/* Inside the mask white shows the bird and black cuts it out (eye, wing, the ring around the dot). */
function sparrow(state = 'idle', cls = '', label = false) {
  const id = 'bdm' + (++birdSeq);
  const W = 'fill="none" stroke="white" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"';
  const K = 'fill="none" stroke="black" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"';
  const svg = fromStatic(`<svg class="sparrow" viewBox="0 0 24 24">
<defs><mask id="${id}" maskUnits="userSpaceOnUse" x="-4" y="-4" width="32" height="32"><rect x="-4" y="-4" width="32" height="32" fill="black"/>
<g class="bd-bird"><g class="bd-body">
<circle cx="11" cy="13.5" r="6.6" fill="white"/><path d="M17.2 10.4l3.9 1.3-3.6 1.9z" fill="white"/><path d="M5.2 15.8l-3.4-.9 1.5 3.4z" fill="white"/>
<g class="bd-eye"><circle class="e-open" cx="14" cy="11.3" r="1.15" fill="black"/><path class="e-happy" d="M12.9 11.7q1.1-1.4 2.2 0" ${K}/><path class="e-closed" d="M12.9 11.5h2.2" ${K}/><circle class="e-wide" cx="14" cy="11.3" r="1.6" fill="black"/></g>
<path d="M6.8 13.4q2.3 3.6 6.4 2.3" ${K}/></g>
<path d="M9.6 20.1v1.9M12.6 20.1v1.9" ${W}/></g>
<g class="bd-mark bd-chirp"><path d="M19.6 7l1.3-1.6M21.3 9.2l1.9-.5" ${W}/></g>
<g class="bd-mark bd-z"><path d="M17 2.2h3l-3 3.4h3" ${W} stroke-width="1.2"/></g>
<g class="bd-mark bd-bang"><path d="M20.8 1.2v4.2" ${W}/><circle cx="20.8" cy="8.2" r="1.05" fill="white"/></g>
<g class="bd-mark bd-dot"><circle cx="4.6" cy="4.8" r="3.9" fill="black"/><circle cx="4.6" cy="4.8" r="2.6" fill="white"/></g>
</mask></defs><rect x="-4" y="-4" width="32" height="32" fill="currentColor" mask="url(#${id})"/></svg>`);
  if (cls) svg.classList.add(...cls.split(/\s+/).filter(Boolean));
  svg.dataset.state = state;
  if (label) { svg.setAttribute('role', 'img'); svg.setAttribute('aria-label', typeof label === 'string' ? label : SPARROW_LABEL[state]); }
  else { svg.setAttribute('aria-hidden', 'true'); svg.setAttribute('focusable', 'false'); }
  return svg;
}
function setSparrow(el, state) {
  if (!el || el.dataset.state === state) return;
  el.dataset.state = state;
  if (el.hasAttribute('aria-label')) el.setAttribute('aria-label', SPARROW_LABEL[state]);
  el.classList.remove(...[...el.classList].filter(c => c.startsWith('anim-')));
  void el.getBoundingClientRect();
  el.classList.add('anim-' + state);
  setTimeout(() => el.classList.remove('anim-' + state), 2000);
}
/* An idle Sẻ blinks once every 2 to 3 minutes; never with Reduce Motion. */
function blinkAll() { if (reduced()) return; $$('.sparrow[data-state="idle"]').forEach(p => { p.classList.add('blink'); setTimeout(() => p.classList.remove('blink'), 340); }); }
(function scheduleBlink() { setTimeout(() => { blinkAll(); scheduleBlink(); }, 120000 + Math.random() * 60000); })();

/* =====================================================================
   MOTION FUNCTIONS
   ===================================================================== */
/** Swap text with a short vertical roll; instant with Reduce Motion. */
function rollText(el, text) {
  if (!el) return; text = String(text);
  const cur = el.dataset.v ?? el.textContent; if (cur === text) return;
  el.dataset.v = text;
  if (reduced()) { el.textContent = text; return; }
  el.replaceChildren(h('span', { class: 'r-out', 'aria-hidden': 'true', text: cur }), h('span', { class: 'r-in', text }));
  clearTimeout(el._rt); el._rt = setTimeout(() => { el.textContent = text; }, 360);
}
/** Number counts up or down to its new value (600 ms); instant with Reduce Motion. */
function countTo(el, to) {
  const from = Number(String(el.textContent).replace(/\D/g, '')) || 0;
  if (from === to || reduced()) { el.textContent = num(to); return; }
  const t0 = performance.now(), D = 600;
  cancelAnimationFrame(el._raf);
  const step = t => { const k = Math.min(1, (t - t0) / D), e = 1 - Math.pow(1 - k, 3); el.textContent = num(Math.round(from + (to - from) * e)); if (k < 1) el._raf = requestAnimationFrame(step); };
  el._raf = requestAnimationFrame(step);
  const chip = el.closest('#queue'); if (chip) { chip.classList.remove('bump'); void chip.offsetWidth; chip.classList.add('bump'); }
}
/* Flight: a copy of the row travels to its new place; Reduce Motion swaps it for a short fade. */
function flyRow(fromEl, toEl, { shrink = false } = {}) {
  return new Promise(res => {
    if (!fromEl || !toEl || reduced()) return res();
    const a = fromEl.getBoundingClientRect(), b = toEl.getBoundingClientRect();
    if (!a.width || !b.width) return res();
    const c = fromEl.cloneNode(true); c.classList.add('flyer'); c.removeAttribute('id');
    $$('[id]', c).forEach(x => x.removeAttribute('id'));
    $$('button', c).forEach(x => x.remove());
    c.setAttribute('aria-hidden', 'true');
    Object.assign(c.style, { left: a.left + 'px', top: a.top + 'px', width: a.width + 'px', height: a.height + 'px' });
    document.body.appendChild(c);
    const dx = b.left - a.left + (shrink ? (b.width - a.width) / 2 : 0), dy = b.top - a.top + (shrink ? (b.height - a.height) / 2 : 0);
    requestAnimationFrame(() => requestAnimationFrame(() => { c.style.transform = `translate(${dx}px, ${dy}px) scale(${shrink ? .3 : 1})`; if (shrink) c.style.opacity = '0'; }));
    setTimeout(() => { c.remove(); res(); }, 440);
  });
}
function collapseRow(el) {
  if (!el) return Promise.resolve();
  if (reduced()) { el.style.opacity = '0'; return sleep(150); }
  el.style.height = el.offsetHeight + 'px'; el.classList.add('collapse'); void el.offsetHeight;
  Object.assign(el.style, { height: '0px', opacity: '0', paddingTop: '0', paddingBottom: '0', marginTop: '-6px' });
  return sleep(230);
}

/* =====================================================================
   MOTION LAYER
   Reveal on scroll, scroll progress, frosted top bar, cursor ring and glow, aurora parallax,
   spotlight, magnetic buttons, click ripples, Sẻ eyes that follow the pointer,
   sliding indicators. Every effect answers the user's pointer or scroll and settles when it stops;
   none loops on its own. Reduce Motion turns all of them off.
   ===================================================================== */
const FX = { seen: new Set(), x: innerWidth / 2, y: innerHeight / 3, rx: innerWidth / 2, ry: innerHeight / 3, hx: innerWidth / 2, hy: innerHeight / 3, raf: 0, sraf: 0, mouse: false, hot: false };
const finePointer = matchMedia('(pointer: fine)');
FX.io = new IntersectionObserver(es => es.forEach(e => {
  if (!e.isIntersecting) return;
  e.target.classList.add('shown'); FX.seen.add(e.target.dataset.reveal); FX.io.unobserve(e.target);
}), { threshold: .1, rootMargin: '0px 0px -6% 0px' });
/** Elements seen once show at once when re-rendered, so live updates never replay the entrance. */
function scanReveals(root) {
  const els = [...(root.matches && root.matches('[data-reveal]') ? [root] : []), ...root.querySelectorAll('[data-reveal]:not(.shown)')];
  for (const el of els) {
    if (FX.seen.has(el.dataset.reveal)) { el.classList.add('shown', 'instant'); setTimeout(() => el.classList.remove('instant'), 60); }
    else FX.io.observe(el);
  }
}
function positionSeg(seg) {
  if (!seg) return;
  const ind = $(':scope > .ind', seg), on = $(':scope > [aria-checked="true"], :scope > [aria-selected="true"], :scope > [aria-current="true"]', seg);
  if (!ind) return;
  if (!on || !on.offsetWidth) { ind.style.opacity = 0; return; }
  ind.style.opacity = 1; ind.style.width = on.offsetWidth + 'px'; ind.style.transform = `translateX(${on.offsetLeft}px)`;
  if (!seg.classList.contains('ready')) requestAnimationFrame(() => seg.classList.add('ready'));
}
let segQueued = false;
function positionSegs() { if (segQueued) return; segQueued = true; requestAnimationFrame(() => { segQueued = false; $$('.seg').forEach(positionSeg); }); }

function fxKick() { if (!FX.raf) FX.raf = requestAnimationFrame(fxTick); }
function fxTick() {
  FX.raf = 0;
  const rm = reduced(), ring = $('#cursor-ring'), halo = $('#cursor-halo');
  if (!ring || !halo) return;
  FX.rx += (FX.x - FX.rx) * .3; FX.ry += (FX.y - FX.ry) * .3;
  FX.hx += (FX.x - FX.hx) * .08; FX.hy += (FX.y - FX.hy) * .08;
  const showCursor = finePointer.matches && FX.mouse && !rm;
  ring.classList.toggle('on', showCursor); halo.classList.toggle('on', showCursor);
  if (showCursor) {
    ring.classList.toggle('hot', FX.hot);
    ring.style.transform = `translate3d(${FX.rx}px, ${FX.ry}px, 0)`;
    halo.style.transform = `translate3d(${FX.hx}px, ${FX.hy}px, 0)`;
  }
  const b = $$('.aurora i'), mx = FX.hx / innerWidth - .5, my = FX.hy / innerHeight - .5, sy = scrollY, sh = document.documentElement.scrollHeight - innerHeight, sp = sh > 0 ? scrollY / sh : 0;
  if (rm) b.forEach(x => { x.style.transform = ''; });
  else if (b.length === 3) {
    b[0].style.transform = `translate3d(${mx * 60 + sp * 220}px, ${my * 36 - sy * .12}px, 0) scale(${1 + sp * .5})`;
    b[1].style.transform = `translate3d(${-mx * 70 - sp * 260}px, ${-my * 44 - sy * .05 + sp * 180}px, 0) scale(${1.2 - sp * .35})`;
    b[2].style.transform = `translate3d(${mx * 36 - sp * 120}px, ${-my * 30 - sy * .2}px, 0) scale(${.9 + sp * .6})`;
  }
  $$('.sparrow.track').forEach(p => {
    const eyes = $('.bd-eye', p); if (!eyes) return;
    if (rm || !FX.mouse) { eyes.style.translate = ''; return; }
    const r = p.getBoundingClientRect(); if (!r.width || r.bottom < 0 || r.top > innerHeight) return;
    const dx = FX.x - (r.left + r.width / 2), dy = FX.y - (r.top + r.height * .6), d = Math.hypot(dx, dy) || 1, k = Math.min(1, d / 260);
    eyes.style.translate = `${(dx / d * .7 * k).toFixed(2)}px ${(dy / d * .5 * k).toFixed(2)}px`;
  });
  if (Math.abs(FX.x - FX.hx) + Math.abs(FX.y - FX.hy) > .6) fxKick();
}
const HOT = 'a, button, [role="radio"], [role="tab"], label.switch, select, input[type=range], input[type=checkbox]';

/* Tooltips near a screen edge slide inward so they stay readable. */
function placeTip(e) {
  const el = e.target.closest && e.target.closest('[data-tip]'); if (!el) return;
  const r = el.getBoundingClientRect(), half = Math.min(240, innerWidth * .7) / 2, c = r.left + r.width / 2;
  el.style.setProperty('--tip-dx', Math.round(Math.max(8 + half - c, Math.min(0, innerWidth - 8 - half - c))) + 'px');
}
/** Scroll scrub: write how far the hero has left and how far each scene and row has come in. */
const clamp01 = v => v < 0 ? 0 : v > 1 ? 1 : v;
function scrubScroll() {
  if (reduced()) return;
  const H = innerHeight, room = document.documentElement.scrollHeight - H - scrollY, hero = $('.me .scene.hero');
  /* 0 when the top edge sits at the bottom of the screen, 1 once it has risen by `span` of the screen,
     or sooner if the page cannot scroll that far, so nothing near the end stays half played. */
  const enter = (r, span) => { const end = Math.max(H * (1 - span), r.top - room); return end >= H - 1 ? 1 : clamp01((H - r.top) / (H - end)); };
  if (hero) { const r = hero.getBoundingClientRect(); hero.style.setProperty('--x', clamp01((-r.top - r.height * .15) / (r.height * .6)).toFixed(4)); }
  $$('.me .scene:not(.hero)').forEach(sc => sc.style.setProperty('--p', enter(sc.getBoundingClientRect(), .6).toFixed(4)));
  $$('.me .wrow').forEach(el => { const r = el.getBoundingClientRect(); if (r.height) el.style.setProperty('--p', enter(r, .22).toFixed(4)); });
}
let scrubQueued = false;
function queueScrub() { if (scrubQueued) return; scrubQueued = true; requestAnimationFrame(() => { scrubQueued = false; scrubScroll(); }); }

/* The listeners need the body; motion.js runs in <head>. */
document.addEventListener('DOMContentLoaded', () => {
  new MutationObserver(ms => { for (const m of ms) for (const n of m.addedNodes) if (n.nodeType === 1) scanReveals(n); positionSegs(); queueScrub(); }).observe(document.body, { childList: true, subtree: true });
  scanReveals(document.body);
  /* Page entrance when the browser has no cross-document View Transitions. */
  if (!('onpagereveal' in window)) { const a = $('#app'); if (a) a.classList.add('enter'); }
});
addEventListener('resize', positionSegs);
addEventListener('resize', queueScrub);
addEventListener('pointermove', e => {
  if (e.pointerType !== 'mouse') return;
  FX.x = e.clientX; FX.y = e.clientY; FX.mouse = true;
  const hot = e.target.closest && e.target.closest(HOT);
  FX.hot = !!hot && !hot.disabled && !hot.closest('[inert]');
  fxKick();
  const s = e.target.closest && e.target.closest('.spot');
  if (s) { const r = s.getBoundingClientRect(); s.style.setProperty('--sx', (e.clientX - r.left) + 'px'); s.style.setProperty('--sy', (e.clientY - r.top) + 'px'); }
  if (reduced()) return;
  const m = e.target.closest && e.target.closest('[data-magnetic]');
  if (m && !m.disabled) { const r = m.getBoundingClientRect(); m.style.translate = `${((e.clientX - r.left - r.width / 2) * .18).toFixed(1)}px ${((e.clientY - r.top - r.height / 2) * .28).toFixed(1)}px`; }
}, { passive: true });
document.addEventListener('pointerout', e => {
  const el = e.target.closest && e.target.closest('[data-magnetic]');
  if (el && !el.contains(e.relatedTarget)) el.style.translate = '';
}, { passive: true });
document.documentElement.addEventListener('mouseleave', () => { FX.mouse = false; fxKick(); });
document.addEventListener('pointerdown', e => {
  const ring = $('#cursor-ring'); if (ring) ring.classList.add('down');
  const w = e.target.closest && e.target.closest('.slider-wrap'); if (w) w.classList.add('dragging');
  const b = e.target.closest && e.target.closest('.btn, .chip, .seg > button');
  if (!b || b.disabled || reduced() || b.closest('[inert]')) return;
  const r = b.getBoundingClientRect(), s = Math.max(r.width, r.height) * 2.2;
  const sp = h('span', { class: 'ripple', 'aria-hidden': 'true' });
  Object.assign(sp.style, { width: s + 'px', height: s + 'px', left: (e.clientX - r.left - s / 2) + 'px', top: (e.clientY - r.top - s / 2) + 'px' });
  b.appendChild(sp); setTimeout(() => sp.remove(), 600);
}, { passive: true });
addEventListener('pointerup', () => {
  const ring = $('#cursor-ring'); if (ring) ring.classList.remove('down');
  $$('.slider-wrap.dragging').forEach(w => w.classList.remove('dragging'));
}, { passive: true });
addEventListener('scroll', () => {
  if (FX.sraf) return;
  FX.sraf = requestAnimationFrame(() => {
    FX.sraf = 0;
    const hgt = document.documentElement.scrollHeight - innerHeight;
    document.documentElement.style.setProperty('--sp', hgt > 0 ? (scrollY / hgt).toFixed(4) : 0);
    const tb = $('#topbar'); if (tb) tb.classList.toggle('scrolled', scrollY > 8);
    scrubScroll();
    fxTick();
  });
}, { passive: true });
document.addEventListener('pointerover', placeTip, { passive: true });
document.addEventListener('focusin', placeTip);
