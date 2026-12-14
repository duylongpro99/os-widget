/* What's up web app prototype: sample data and a fake API.
 *
 * The page only talks to window.WhatsUpMock.request(method, path, body). The real app replaces it with
 * api(path, init) in web/assets/session.js (same origin, cookie session, JSON) and keeps the error shape: the
 * promise rejects with {error: '<code>'}. A 204 answer resolves to null.
 * Routes, bodies and error codes follow the API table in
 * plans/261202-1503-multi-user-web-app/phase-03-worker-auth-and-api.md.
 *
 * Shapes the page relies on:
 * - store item: {id, slug, name, source_lang, target_langs, description, price_vnd,
 *   counts: {total, kinds: {word, phrase, idiom, collocation}}, owned, enabled}
 * - store pack (GET /api/store/{slug}): a store item plus sources [{name, url, license}] and up to six samples
 *   [{word, kind, ipa, translations: {<lang>: {gloss}}}]
 * - word row (GET /api/words): {pack_id, source_lang, word, gloss, sent_at, known_at}; gloss is the first
 *   target language's gloss, else the first source definition
 */
(function () {
  'use strict';
  const MIN = 60000, HOUR = 3600000, DAY = 86400000;
  const now = Date.now();
  const OWNER = 'chu.du.an@gmail.com', USER = 'lan.nguyen@gmail.com';

  const tr = (vi, ja) => (ja ? { vi: { gloss: vi }, ja: { gloss: ja } } : { vi: { gloss: vi } });
  /* Every pack the owner imported. Only published ones reach the store; price_vnd 0 means free. */
  const PACKS = [
    { id: 'p-en-core', slug: 'en-core', name: 'Tiếng Anh thông dụng', status: 'published', source_lang: 'en', target_langs: ['vi', 'ja'], price_vnd: 0,
      description: '3.000 từ và cụm từ hay gặp nhất trong sách báo và hội thoại hằng ngày, có nghĩa tiếng Việt và tiếng Nhật.',
      counts: { total: 3000, kinds: { word: 2640, phrase: 220, idiom: 80, collocation: 60 } },
      sources: [{ name: 'Wiktionary (bản tiếng Anh)', license: 'CC BY-SA 4.0', url: 'https://en.wiktionary.org' },
                { name: 'Danh sách tần suất từ OpenSubtitles', license: 'CC BY-SA 4.0', url: 'https://opus.nlpl.eu' }],
      samples: [
        { word: 'ephemeral', kind: 'word', ipa: '/ɪˈfem.ər.əl/', translations: tr('phù du, chóng tàn') },
        { word: 'garrulous', kind: 'word', ipa: '/ˈɡær.əl.əs/', translations: tr('nói nhiều, ba hoa') },
        { word: 'heavy rain', kind: 'collocation', ipa: null, translations: tr('mưa to', '大雨') },
        { word: 'meticulous', kind: 'word', ipa: '/məˈtɪk.jə.ləs/', translations: tr('tỉ mỉ, kỹ lưỡng', '細心の注意を払う') },
        { word: 'resilient', kind: 'word', ipa: '/rɪˈzɪl.i.ənt/', translations: tr('kiên cường, mau phục hồi', '回復力のある') },
        { word: 'serendipity', kind: 'word', ipa: '/ˌser.ənˈdɪp.ə.ti/', translations: tr('sự tình cờ may mắn', '思いがけない幸運な発見') }
      ] },
    { id: 'p-en-academic', slug: 'en-academic', name: 'Tiếng Anh học thuật', status: 'published', source_lang: 'en', target_langs: ['vi'], price_vnd: 0,
      description: '570 họ từ thường gặp trong bài báo khoa học và giáo trình đại học.',
      counts: { total: 570, kinds: { word: 570 } },
      sources: [{ name: 'Academic Word List (Coxhead)', license: 'Dùng cho giáo dục', url: 'https://www.wgtn.ac.nz' }],
      samples: [
        { word: 'coherent', kind: 'word', ipa: '/kəʊˈhɪə.rənt/', translations: tr('mạch lạc') },
        { word: 'derive', kind: 'word', ipa: '/dɪˈraɪv/', translations: tr('bắt nguồn, suy ra') },
        { word: 'empirical', kind: 'word', ipa: '/ɪmˈpɪr.ɪ.kəl/', translations: tr('dựa trên thực nghiệm') },
        { word: 'hypothesis', kind: 'word', ipa: '/haɪˈpɒθ.ə.sɪs/', translations: tr('giả thuyết') }
      ] },
    { id: 'p-en-idioms', slug: 'en-idioms', name: 'Thành ngữ tiếng Anh', status: 'published', source_lang: 'en', target_langs: ['vi'], price_vnd: 0,
      description: '420 thành ngữ và cụm từ người bản xứ dùng hằng ngày, kèm nghĩa tiếng Việt tự nhiên.',
      counts: { total: 420, kinds: { phrase: 120, idiom: 300 } },
      sources: [{ name: 'Tuyển chọn của What\'s up', license: 'Bản quyền What\'s up', url: '' }],
      samples: [
        { word: 'break the ice', kind: 'idiom', ipa: null, translations: tr('phá vỡ sự ngại ngùng') },
        { word: 'call it a day', kind: 'idiom', ipa: null, translations: tr('nghỉ tay, dừng việc hôm nay') },
        { word: 'hit the sack', kind: 'idiom', ipa: null, translations: tr('đi ngủ') },
        { word: 'once in a blue moon', kind: 'idiom', ipa: null, translations: tr('năm thì mười hoạ') },
        { word: 'piece of cake', kind: 'idiom', ipa: null, translations: tr('dễ như ăn bánh') },
        { word: 'under the weather', kind: 'idiom', ipa: null, translations: tr('hơi mệt, không khoẻ') }
      ] },
    { id: 'p-ja-n5', slug: 'ja-n5', name: 'Tiếng Nhật N5', status: 'published', source_lang: 'ja', target_langs: ['vi'], price_vnd: 49000,
      description: '800 từ cho người mới bắt đầu, kèm cách đọc kana và romaji.',
      counts: { total: 800, kinds: { word: 760, phrase: 40 } },
      sources: [{ name: 'JMdict', license: 'CC BY-SA 4.0', url: 'https://www.edrdg.org/jmdict/j_jmdict.html' }],
      samples: [
        { word: '友達', kind: 'word', ipa: 'ともだち · tomodachi', translations: tr('bạn bè') },
        { word: '勉強', kind: 'word', ipa: 'べんきょう · benkyō', translations: tr('việc học') },
        { word: '学校', kind: 'word', ipa: 'がっこう · gakkō', translations: tr('trường học') },
        { word: '毎日', kind: 'word', ipa: 'まいにち · mainichi', translations: tr('mỗi ngày') },
        { word: '静か', kind: 'word', ipa: 'しずか · shizuka', translations: tr('yên tĩnh') },
        { word: '食べる', kind: 'word', ipa: 'たべる · taberu', translations: tr('ăn') }
      ] },
    { id: 'p-en-travel', slug: 'en-travel', name: 'Tiếng Anh du lịch', status: 'draft', source_lang: 'en', target_langs: ['vi'], price_vnd: 0,
      description: '', counts: { total: 42, kinds: { word: 30, phrase: 12 } }, sources: [], samples: [] }
  ];

  const row = (pack, source_lang, word, gloss, sent, known) => ({ pack_id: pack, source_lang, word, gloss, sent_at: sent, known_at: known || null });
  const db = {
    session: null,
    /* Each account was created from a Mac; owned packs map pack id -> enabled. The owner keeps every pack. */
    accounts: {
      [OWNER]: { created_at: now - 40 * DAY, devices: 2, vocab_enabled: true, interval_minutes: 60, timezone: 'Asia/Saigon',
        packs: { 'p-en-core': true, 'p-en-academic': false, 'p-en-idioms': false, 'p-ja-n5': false, 'p-en-travel': false },
        words: [
          row('p-en-core', 'en', 'serendipity', 'sự tình cờ may mắn', now - 12 * MIN),
          row('p-en-core', 'en', 'meticulous', 'tỉ mỉ, kỹ lưỡng', now - 72 * MIN),
          row('p-en-core', 'en', 'garrulous', 'nói nhiều, ba hoa', now - 132 * MIN),
          row('p-en-core', 'en', 'ephemeral', 'phù du, chóng tàn', now - 192 * MIN),
          row('p-en-core', 'en', 'resilient', 'kiên cường, mau phục hồi', now - 252 * MIN),
          row('p-en-core', 'en', 'ubiquitous', 'có mặt khắp nơi', now - 312 * MIN),
          row('p-en-core', 'en', 'benevolent', 'nhân hậu, tốt bụng', now - 9 * DAY, now - 2 * DAY),
          row('p-en-core', 'en', 'frugal', 'tằn tiện, tiết kiệm', now - 12 * DAY, now - 3 * DAY),
          row('p-en-core', 'en', 'candid', 'thẳng thắn', now - 6 * DAY, now - 5 * DAY),
          row('p-en-core', 'en', 'eloquent', 'hùng hồn, lưu loát', now - 20 * DAY, now - 9 * DAY)
        ] },
      [USER]: { created_at: now - 18 * DAY, devices: 1, vocab_enabled: true, interval_minutes: 30, timezone: 'Asia/Saigon', packs: {}, words: [] }
    },
    others: [
      { email: 'minh.pham@gmail.com', created_at: now - 15 * DAY, devices: 1, packs: ['Tiếng Anh học thuật'], last_card_at: now - 3 * HOUR, is_owner: false },
      { email: 'thu.ha@gmail.com', created_at: now - 9 * DAY, devices: 2, packs: ['Tiếng Anh thông dụng', 'Thành ngữ tiếng Anh'], last_card_at: now - 26 * HOUR, is_owner: false },
      { email: 'quang.le@gmail.com', created_at: now - 4 * DAY, devices: 1, packs: [], last_card_at: null, is_owner: false },
      { email: 'bao.tran@gmail.com', created_at: now - 6 * HOUR, devices: 1, packs: ['Tiếng Anh thông dụng'], last_card_at: now - 40 * MIN, is_owner: false }
    ]
  };

  const clone = x => (x === undefined ? null : JSON.parse(JSON.stringify(x)));
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  const fail = (error, status) => { const e = new Error(error); e.error = error; e.status = status; throw e; };
  const account = () => { const a = db.session && db.accounts[db.session]; if (!a) fail('unauthorized', 401); return a; };
  const admin = () => { account(); if (db.session !== OWNER) fail('forbidden', 403); };
  const published = () => PACKS.filter(p => p.status === 'published');
  const storeItem = (p, a) => ({ id: p.id, slug: p.slug, name: p.name, source_lang: p.source_lang, target_langs: p.target_langs,
    description: p.description, price_vnd: p.price_vnd, counts: p.counts, owned: p.id in a.packs, enabled: !!a.packs[p.id] });
  const findWord = (a, pack, word) => { const w = a.words.find(x => x.pack_id === pack && x.word === word); if (!w) fail('not_found', 404); return w; };
  const RECENT = 7 * DAY;
  const userRow = email => { const a = db.accounts[email], last = a.words.reduce((m, w) => Math.max(m, w.sent_at || 0), 0) || null;
    return { email, created_at: a.created_at, devices: a.devices, packs: PACKS.filter(p => p.id in a.packs).map(p => p.name), last_card_at: last, is_owner: email === OWNER }; };
  const adminPack = p => ({ slug: p.slug, name: p.name, source_lang: p.source_lang, target_langs: p.target_langs, status: p.status,
    description: p.description, price_vnd: p.price_vnd, counts: p.counts });

  const routes = [
    /* Sign-in: the code comes from the Mac app. The demo control `code` decides the answer. */
    ['POST', /^\/api\/login$/, (m, b) => {
      const email = String(b.email || '').trim().toLowerCase();
      if (!db.accounts[email] || !/^\d{6}$/.test(String(b.code || '')) || WhatsUpMock.code === 'wrong') fail('invalid_code', 400);
      db.session = email; return null;
    }],
    ['POST', /^\/api\/logout$/, () => { db.session = null; return null; }],
    ['GET', /^\/api\/me$/, () => { const a = account(); return { email: db.session, is_admin: db.session === OWNER, vocab_enabled: a.vocab_enabled, interval_minutes: a.interval_minutes, timezone: a.timezone }; }],
    ['PATCH', /^\/api\/me$/, (m, b) => {
      const a = account();
      for (const k of ['vocab_enabled', 'interval_minutes', 'timezone']) if (k in b) a[k] = b[k];
      return { email: db.session, is_admin: db.session === OWNER, vocab_enabled: a.vocab_enabled, interval_minutes: a.interval_minutes, timezone: a.timezone };
    }],
    ['GET', /^\/api\/store$/, () => { const a = account(); return published().map(p => storeItem(p, a)); }],
    ['GET', /^\/api\/store\/([\w-]+)$/, m => {
      const a = account(), p = published().find(x => x.slug === m[1]);
      if (!p) fail('not_found', 404);
      return { ...storeItem(p, a), sources: p.sources, samples: p.samples.slice(0, 6) };
    }],
    ['POST', /^\/api\/library\/([\w-]+)$/, m => {
      const a = account(), p = published().find(x => x.id === m[1]);
      if (!p) fail('not_found', 404);
      if (!(p.id in a.packs)) { if (p.price_vnd > 0) fail('not_for_sale', 402); a.packs[p.id] = true; }
      return null;
    }],
    ['PUT', /^\/api\/library\/([\w-]+)$/, (m, b) => { const a = account(); if (!(m[1] in a.packs)) fail('not_found', 404); a.packs[m[1]] = !!b.enabled; return null; }],
    ['GET', /^\/api\/words\?filter=(recent|known)$/, m => {
      const a = account(), t = Date.now();
      const rows = m[1] === 'known' ? a.words.filter(w => w.known_at).sort((x, y) => y.known_at - x.known_at)
        : a.words.filter(w => !w.known_at && w.sent_at && t - w.sent_at < RECENT).sort((x, y) => y.sent_at - x.sent_at);
      return rows;
    }],
    ['POST', /^\/api\/known$/, (m, b) => { findWord(account(), b.pack_id, b.word).known_at = Date.now(); return null; }],
    ['DELETE', /^\/api\/known\/([\w-]+)\/(.+)$/, m => { findWord(account(), m[1], decodeURIComponent(m[2])).known_at = null; return null; }],
    ['GET', /^\/api\/admin\/users$/, () => { admin(); return [userRow(OWNER), userRow(USER), ...db.others]; }],
    ['GET', /^\/api\/admin\/packs$/, () => { admin(); return PACKS.map(adminPack); }],
    ['PATCH', /^\/api\/admin\/packs\/([\w-]+)$/, (m, b) => {
      admin();
      const p = PACKS.find(x => x.slug === m[1]); if (!p) fail('not_found', 404);
      if ('description' in b) p.description = String(b.description);
      if ('price_vnd' in b) { if (!Number.isInteger(b.price_vnd) || b.price_vnd < 0) fail('bad_request', 400); p.price_vnd = b.price_vnd; }
      return adminPack(p);
    }]
  ];

  const WhatsUpMock = {
    PACKS, OWNER, USER,
    /** Set by the demo controls: 'network' | 'session' | 'server' fails the next request once. */
    failNext: null,
    /** Slow network: every request waits about two seconds, to show loading states. */
    slow: false,
    /** Answer to the next sign-in: 'ok' or 'wrong' (invalid_code; the API uses it for a wrong, expired or used-up code). */
    code: 'ok',
    /** Prototype only: switch the signed-in account without the code step. */
    signInAs(email) { db.session = email; },
    async request(method, path, body) {
      await sleep(this.slow ? 1800 + Math.random() * 600 : 280 + Math.random() * 420);
      const f = this.failNext;
      if (f) { this.failNext = null; if (this.onFailConsumed) this.onFailConsumed();
        if (f === 'network') fail('network', 0);
        if (f === 'session') fail('unauthorized', 401);
        fail('server_error', 500); }
      for (const [mth, re, fn] of routes) { const m = path.match(re); if (m && mth === method) return clone(fn(m, body || {})); }
      fail('not_found', 404);
    }
  };
  window.WhatsUpMock = WhatsUpMock;
})();
