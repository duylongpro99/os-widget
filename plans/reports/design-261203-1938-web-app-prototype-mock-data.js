/* What's up web app prototype: sample data and a fake API.
 *
 * The page only talks to window.WhatsUpMock.request(method, path, body). To use the real Worker, replace that
 * function with fetch(path, {method, headers: {Authorization: 'Bearer ' + token}, body}) and keep the same
 * error shape: the promise rejects with {error: 'network' | 'unauthorized' | 'server_error'}.
 * Routes follow plans/261202-1503-multi-user-web-app/phase-04-web-app.md and
 * plans/261202-1505-enrichment-pipeline/phase-08-web-admin-and-end-to-end.md; exact paths are illustrative.
 */
(function () {
  'use strict';
  const MIN = 60000, HOUR = 3600000, DAY = 86400000;
  const now = Date.now();

  /* Real English words with Vietnamese (and a few Japanese) translations. `src` is the translation source:
     azure, google, deepl or reviewed (edited by the admin through CSV). */
  const WORDS = [
    { id: 'w1', pack: 'en-core', word: 'serendipity', ipa: '/ˌser.ənˈdɪp.ə.ti/', pos: 'noun',
      gloss: 'luck in finding good things by chance', def: 'The fact of finding interesting or valuable things by chance.',
      ex: 'Meeting her at that tiny bookshop was pure serendipity.',
      tr: { vi: { src: 'azure', gloss: 'sự tình cờ may mắn', def: 'Việc tình cờ tìm thấy điều thú vị hoặc quý giá mà không hề cố tìm.', ex: 'Gặp cô ấy ở hiệu sách nhỏ ấy hoàn toàn là một sự tình cờ may mắn.' },
            ja: { src: 'deepl', gloss: '思いがけない幸運な発見', def: '偶然に面白いものや価値あるものを見つけること。', ex: 'あの小さな本屋で彼女に会えたのは、まさに偶然の幸運だった。' } } },
    { id: 'w2', pack: 'en-core', word: 'meticulous', ipa: '/məˈtɪk.jə.ləs/', pos: 'adjective',
      gloss: 'very careful about every detail', def: 'Very careful and precise, paying great attention to every detail.',
      ex: 'She keeps meticulous notes of every meeting.',
      tr: { vi: { src: 'google', gloss: 'tỉ mỉ, kỹ lưỡng', def: 'Rất cẩn thận và chính xác, chú ý tới từng chi tiết nhỏ.', ex: 'Cô ấy ghi chép tỉ mỉ mọi cuộc họp.' },
            ja: { src: 'deepl', gloss: '細心の注意を払う', def: 'あらゆる細部に注意を払い、とても慎重で正確なこと。', ex: '彼女はすべての会議を細かく記録している。' } } },
    { id: 'w3', pack: 'en-core', word: 'garrulous', ipa: '/ˈɡær.əl.əs/', pos: 'adjective',
      gloss: 'talking a lot', def: 'Having the habit of talking a lot, especially about unimportant things.',
      ex: 'Our garrulous neighbour kept us at the door for an hour.',
      tr: { vi: { src: 'deepl', gloss: 'nói nhiều, ba hoa', def: 'Có thói quen nói rất nhiều, nhất là về những chuyện không quan trọng.', ex: 'Ông hàng xóm nói nhiều giữ chúng tôi ở cửa cả tiếng đồng hồ.' } } },
    { id: 'w4', pack: 'en-core', word: 'ephemeral', ipa: '/ɪˈfem.ər.əl/', pos: 'adjective',
      gloss: 'lasting a very short time', def: 'Lasting for only a short time.',
      ex: 'Fame on social media is often ephemeral.',
      tr: { vi: { src: 'google', gloss: 'phù du, chóng tàn', def: 'Chỉ tồn tại trong một thời gian ngắn.', ex: 'Sự nổi tiếng trên mạng xã hội thường rất chóng tàn.' } } },
    { id: 'w5', pack: 'en-core', word: 'resilient', ipa: '/rɪˈzɪl.i.ənt/', pos: 'adjective',
      gloss: 'able to recover quickly', def: 'Able to recover quickly after something difficult happens.',
      ex: 'Children are often more resilient than adults think.',
      tr: { vi: { src: 'reviewed', gloss: 'kiên cường, mau phục hồi', def: 'Có khả năng nhanh chóng hồi phục sau khi gặp chuyện khó khăn.', ex: 'Trẻ em thường kiên cường hơn người lớn nghĩ.' },
            ja: { src: 'azure', gloss: '回復力のある', def: '困難なことの後にすぐに立ち直ることができる。', ex: '子どもは大人が思うより回復力があることが多い。' } } },
    { id: 'w6', pack: 'en-core', word: 'ambiguous', ipa: '/æmˈbɪɡ.ju.əs/', pos: 'adjective',
      gloss: 'having more than one meaning', def: 'Able to be understood in more than one way.',
      ex: 'The ending of the film is deliberately ambiguous.', tr: {} },
    { id: 'w7', pack: 'en-core', word: 'ubiquitous', ipa: '/juːˈbɪk.wɪ.təs/', pos: 'adjective',
      gloss: 'seeming to be everywhere', def: 'Seeming to be everywhere at the same time.',
      ex: 'Smartphones have become ubiquitous in daily life.',
      tr: { vi: { src: 'azure', gloss: 'có mặt khắp nơi', def: 'Dường như có mặt ở khắp mọi nơi cùng lúc.', ex: 'Điện thoại thông minh đã có mặt khắp nơi trong đời sống hằng ngày.' } } },
    { id: 'w8', pack: 'en-core', word: 'tenacious', ipa: '/təˈneɪ.ʃəs/', pos: 'adjective',
      gloss: 'not giving up easily', def: 'Holding firmly to an idea or goal and not giving up.',
      ex: 'She is a tenacious negotiator.',
      tr: { vi: { src: 'deepl', gloss: 'bền bỉ, kiên trì', def: 'Giữ vững ý tưởng hoặc mục tiêu và không dễ bỏ cuộc.', ex: 'Cô ấy là một người đàm phán rất bền bỉ.' } } },
    { id: 'w9', pack: 'en-core', word: 'candid', ipa: '/ˈkæn.dɪd/', pos: 'adjective',
      gloss: 'honest and direct', def: 'Honest and telling the truth, even when it may be uncomfortable.',
      ex: 'Thank you for your candid feedback.',
      tr: { vi: { src: 'azure', gloss: 'thẳng thắn', def: 'Trung thực và nói thật, kể cả khi điều đó có thể gây khó chịu.', ex: 'Cảm ơn bạn đã góp ý thẳng thắn.' } } },
    { id: 'w10', pack: 'en-core', word: 'frugal', ipa: '/ˈfruː.ɡəl/', pos: 'adjective',
      gloss: 'careful with money', def: 'Careful to spend only as much money as is necessary.',
      ex: 'They live a frugal life in the countryside.',
      tr: { vi: { src: 'azure', gloss: 'tằn tiện, tiết kiệm', def: 'Cẩn thận chỉ tiêu số tiền thật cần thiết.', ex: 'Họ sống tằn tiện ở vùng quê.' } } },
    { id: 'w11', pack: 'en-core', word: 'eloquent', ipa: '/ˈel.ə.kwənt/', pos: 'adjective',
      gloss: 'fluent and persuasive', def: 'Expressing ideas clearly and in a way that moves people.',
      ex: 'He gave an eloquent speech at the wedding.',
      tr: { vi: { src: 'google', gloss: 'hùng hồn, lưu loát', def: 'Diễn đạt ý tưởng rõ ràng và có sức lay động người nghe.', ex: 'Anh ấy có một bài phát biểu đầy sức lay động trong đám cưới.' } } },
    { id: 'w12', pack: 'en-core', word: 'benevolent', ipa: '/bəˈnev.əl.ənt/', pos: 'adjective',
      gloss: 'kind and helpful', def: 'Kind and wanting to help other people.',
      ex: 'A benevolent stranger paid for our coffee.',
      tr: { vi: { src: 'google', gloss: 'nhân hậu, tốt bụng', def: 'Tử tế và muốn giúp đỡ người khác.', ex: 'Một người lạ tốt bụng đã trả tiền cà phê cho chúng tôi.' } } },
    { id: 'w13', pack: 'en-academic', word: 'hypothesis', ipa: '/haɪˈpɒθ.ə.sɪs/', pos: 'noun',
      gloss: 'an idea to be tested', def: 'An idea that explains something and can be tested by experiment.',
      ex: 'The data did not support our hypothesis.',
      tr: { vi: { src: 'azure', gloss: 'giả thuyết', def: 'Một ý tưởng giải thích điều gì đó và có thể kiểm chứng bằng thí nghiệm.', ex: 'Dữ liệu không ủng hộ giả thuyết của chúng tôi.' } } },
    { id: 'w14', pack: 'en-academic', word: 'coherent', ipa: '/kəʊˈhɪə.rənt/', pos: 'adjective',
      gloss: 'clear and logical', def: 'Logical and well organised, so it is easy to understand.',
      ex: 'Her argument was clear and coherent.',
      tr: { vi: { src: 'deepl', gloss: 'mạch lạc', def: 'Hợp lý và được sắp xếp tốt nên dễ hiểu.', ex: 'Lập luận của cô ấy rõ ràng và mạch lạc.' } } },
    { id: 'w15', pack: 'ja-n5', word: '勉強', ipa: 'べんきょう · benkyō', pos: 'noun',
      gloss: 'study', def: 'Study; the act of learning.', ex: '毎日日本語を勉強します。',
      tr: { vi: { src: 'azure', gloss: 'việc học', def: 'Việc học, sự học tập.', ex: 'Mỗi ngày tôi đều học tiếng Nhật.' } } },
    { id: 'w16', pack: 'ja-n5', word: '友達', ipa: 'ともだち · tomodachi', pos: 'noun',
      gloss: 'friend', def: 'Friend; companion.', ex: '友達と映画を見ました。',
      tr: { vi: { src: 'google', gloss: 'bạn bè', def: 'Bạn, người bạn.', ex: 'Tôi đã xem phim cùng bạn.' } } },
    { id: 'w17', pack: 'ja-n5', word: '静か', ipa: 'しずか · shizuka', pos: 'adjective',
      gloss: 'quiet', def: 'Quiet; peaceful.', ex: 'この部屋は静かです。',
      tr: { vi: { src: 'azure', gloss: 'yên tĩnh', def: 'Yên tĩnh, yên lặng.', ex: 'Căn phòng này yên tĩnh.' } } }
  ];

  const PACKS = [
    { id: 'en-core', name: 'Tiếng Anh thông dụng', source_lang: 'en', targets: ['vi', 'ja'], words: 3000,
      blurb: '3.000 từ hay gặp nhất trong sách báo và hội thoại hằng ngày.',
      sources: [{ name: 'Wiktionary (bản tiếng Anh)', licence: 'CC BY-SA 4.0', url: 'https://en.wiktionary.org' },
                { name: 'Danh sách tần suất từ OpenSubtitles', licence: 'CC BY-SA 4.0', url: 'https://opus.nlpl.eu' }],
      access: 'free', status: 'published' },
    { id: 'en-academic', name: 'Tiếng Anh học thuật', source_lang: 'en', targets: ['vi'], words: 570,
      blurb: '570 họ từ thường gặp trong bài báo khoa học và giáo trình đại học.',
      sources: [{ name: 'Academic Word List (Coxhead)', licence: 'Dùng cho giáo dục', url: 'https://www.wgtn.ac.nz' }],
      access: 'free', status: 'published' },
    { id: 'ja-n5', name: 'Tiếng Nhật N5', source_lang: 'ja', targets: ['vi'], words: 800,
      blurb: '800 từ cho người mới bắt đầu, kèm cách đọc kana và romaji.',
      sources: [{ name: 'JMdict', licence: 'CC BY-SA 4.0', url: 'https://www.edrdg.org/jmdict/j_jmdict.html' }],
      access: 'free', status: 'published' }
  ];

  const db = {
    me: {
      settings: { enabled: true, interval: 60, translation_lang: 'system' },
      packs: { 'en-core': true, 'en-academic': false, 'ja-n5': false },
      recent: [
        { id: 'w1', at: now - 12 * MIN }, { id: 'w2', at: now - 72 * MIN }, { id: 'w3', at: now - 132 * MIN },
        { id: 'w4', at: now - 192 * MIN }, { id: 'w5', at: now - 252 * MIN }, { id: 'w7', at: now - 312 * MIN }
      ],
      known: [{ id: 'w12', at: now - 2 * DAY }, { id: 'w10', at: now - 3 * DAY }, { id: 'w9', at: now - 6 * DAY }, { id: 'w11', at: now - 9 * DAY }],
      devices: [
        { id: 'd1', name: 'MacBook Air', os: 'macOS 15.2', linked: now - 21 * DAY, last: now - 5 * MIN },
        { id: 'd2', name: 'Mac mini ở nhà', os: 'macOS 15.1', linked: now - 64 * DAY, last: now - 26 * HOUR }
      ]
    },
    users: [
      { email: 'chu.du.an@example.com', created: now - 40 * DAY, devices: 2, packs: ['en-core'], last: now - 12 * MIN, admin: true },
      { email: 'lan.nguyen@example.com', created: now - 18 * DAY, devices: 1, packs: ['en-core', 'en-academic'], last: now - 47 * MIN },
      { email: 'minh.pham@example.com', created: now - 15 * DAY, devices: 1, packs: ['ja-n5'], last: now - 3 * HOUR },
      { email: 'thu.ha@example.com', created: now - 9 * DAY, devices: 2, packs: ['en-core'], last: now - 26 * HOUR },
      { email: 'quang.le@example.com', created: now - 4 * DAY, devices: 0, packs: [], last: null },
      { email: 'an.vo@example.com', created: now - 2 * DAY, devices: 1, packs: ['en-core', 'ja-n5'], last: now - 8 * MIN },
      { email: 'bao.tran@example.com', created: now - 6 * HOUR, devices: 1, packs: ['en-academic'], last: now - 40 * MIN }
    ],
    /* Pipeline state per pack: counts move from pending to done or failed while a job runs. */
    adminPacks: [
      { id: 'en-core', name: 'Tiếng Anh thông dụng', status: 'published', source_lang: 'en', targets: ['vi', 'ja'], created: now - 30 * DAY,
        sources: PACKS[0].sources, wordset: WORDS.filter(w => w.pack === 'en-core').map(w => w.word),
        enrich: { pending: 0, done: 2986, failed: 14 },
        tr: { vi: { done: 2971, failed: 3 }, ja: { done: 1840, failed: 0 } },
        failures: [{ word: 'wanna', step: 'enrich', reason: 'Wiktionary chỉ ghi là dạng viết tắt, không có định nghĩa riêng' },
                   { word: 'ok', step: 'enrich', reason: 'Từ quá ngắn, không đủ dữ liệu' },
                   { word: 'ambiguous', step: 'vi', reason: 'Azure trả lỗi 400 với câu ví dụ có dấu nháy lạ' }] },
      { id: 'ja-n5', name: 'Tiếng Nhật N5', status: 'published', source_lang: 'ja', targets: ['vi'], created: now - 12 * DAY,
        sources: PACKS[2].sources, wordset: ['勉強', '友達', '静か'],
        enrich: { pending: 0, done: 800, failed: 0 }, tr: { vi: { done: 800, failed: 0 } }, failures: [] },
      { id: 'en-academic', name: 'Tiếng Anh học thuật', status: 'published', source_lang: 'en', targets: ['vi'], created: now - 8 * DAY,
        sources: PACKS[1].sources, wordset: ['hypothesis', 'coherent'],
        enrich: { pending: 0, done: 568, failed: 2 }, tr: { vi: { done: 566, failed: 0 } },
        failures: [{ word: 'ibid', step: 'enrich', reason: 'Viết tắt tiếng Latinh, nguồn không có mục từ' }] }
    ],
    providers: [
      { id: 'azure', name: 'Azure Translator', used: 1214300, cap: 2000000, enabled: true, last_error: null, exhausted_until: null },
      { id: 'google', name: 'Google Cloud Translation', used: 431200, cap: 500000, enabled: true, last_error: null, exhausted_until: null },
      { id: 'deepl', name: 'DeepL API Free', used: 476800, cap: 500000, enabled: true, last_error: 'Đã chạm ngưỡng 95% lúc 02/12 21:14', exhausted_until: firstOfNextMonth() }
    ],
    jobs: {}
  };

  function firstOfNextMonth() { const d = new Date(); return new Date(d.getFullYear(), d.getMonth() + 1, 1).getTime(); }
  const clone = x => JSON.parse(JSON.stringify(x));
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  const hash = s => { let h = 2166136261; for (const c of s) { h ^= c.codePointAt(0); h = Math.imul(h, 16777619); } return h >>> 0; };

  /* ---------- pipeline simulation ---------- */
  const BATCH = 25, RATE = 9, BATCH_GAP = 6000, THRESHOLD = 0.95, CHARS_PER_WORD = 160;
  function trPending(p, lang) { const t = p.tr[lang]; return Math.max(0, p.enrich.done - t.done - t.failed); }
  function pickProvider() { return db.providers.find(v => v.enabled && !v.exhausted_until && v.used < v.cap * THRESHOLD) || null; }
  function jobKey(packId, step) { return packId + ':' + step; }

  function advance() {
    const t = Date.now();
    for (const key of Object.keys(db.jobs)) {
      const j = db.jobs[key], p = db.adminPacks.find(x => x.id === j.pack);
      if (!p || j.state === 'done') continue;
      if (j.state === 'waiting_batch' && t >= j.nextAt) { j.state = 'running'; j.inBatch = 0; j.last = t; }
      if (j.state === 'quota_wait') { if (pickProvider()) { j.state = 'running'; j.inBatch = 0; j.last = t; } else continue; }
      if (j.state !== 'running') continue;
      let n = Math.floor((t - j.last) / 1000 * RATE);
      if (n <= 0) continue;
      j.last = t;
      while (n-- > 0) {
        const pending = j.step === 'enrich' ? p.enrich.pending : trPending(p, j.step);
        if (pending === 0) { j.state = 'done'; j.finished = t; break; }
        const idx = j.step === 'enrich' ? p.enrich.done + p.enrich.failed : p.tr[j.step].done + p.tr[j.step].failed;
        const word = p.wordset[idx % Math.max(1, p.wordset.length)] || ('từ ' + (idx + 1));
        if (j.step === 'enrich') {
          const bad = !/[aeiouy]/i.test(word) || hash(word) % 17 === 0;
          if (bad) { p.enrich.failed++; p.enrich.pending--; p.failures.unshift({ word, step: 'enrich', reason: !/[aeiouy]/i.test(word) ? 'Không giống một từ tiếng Anh (không có nguyên âm)' : 'Wiktionary không có mục từ này' }); }
          else { p.enrich.done++; p.enrich.pending--; }
        } else {
          const prov = pickProvider();
          if (!prov) { j.state = 'quota_wait'; j.until = Math.min(...db.providers.map(v => v.exhausted_until || firstOfNextMonth())); break; }
          prov.used += CHARS_PER_WORD;
          if (prov.used >= prov.cap * THRESHOLD) { prov.exhausted_until = firstOfNextMonth(); prov.last_error = 'Đã chạm ngưỡng 95%, tạm dừng tới đầu tháng sau'; }
          if (hash(word + j.step) % 41 === 0) { p.tr[j.step].failed++; p.failures.unshift({ word, step: j.step, reason: prov.name + ' trả lỗi 429 (quá nhiều yêu cầu), sẽ thử lại ở lần chạy sau' }); }
          else p.tr[j.step].done++;
        }
        j.inBatch++;
        if (j.inBatch >= BATCH) { j.batch++; j.state = 'waiting_batch'; j.nextAt = t + BATCH_GAP; break; }
      }
    }
  }

  function packView(p) {
    advance();
    const jobs = {};
    for (const step of ['enrich', ...p.targets]) {
      const j = db.jobs[jobKey(p.id, step)];
      jobs[step] = j ? { state: j.state, batch: j.batch, next_at: j.nextAt || null, until: j.until || null } : { state: 'idle' };
    }
    const tr = {};
    for (const l of p.targets) tr[l] = { pending: trPending(p, l), done: p.tr[l].done, failed: p.tr[l].failed };
    return { id: p.id, name: p.name, status: p.status, source_lang: p.source_lang, targets: p.targets, created: p.created,
      sources: p.sources, words: p.enrich.pending + p.enrich.done + p.enrich.failed,
      enrich: { ...p.enrich }, tr, jobs, failures: p.failures.slice(0, 50) };
  }

  /* ---------- routes ---------- */
  const fail = (error, status) => { const e = new Error(error); e.error = error; e.status = status; throw e; };
  const routes = [
    ['GET', /^\/api\/me$/, () => ({ settings: db.me.settings, packs: db.me.packs, recent: db.me.recent, known: db.me.known, devices: db.me.devices })],
    ['PUT', /^\/api\/me\/settings$/, (m, b) => { Object.assign(db.me.settings, b); return db.me.settings; }],
    ['PUT', /^\/api\/me\/packs\/([\w-]+)$/, (m, b) => { db.me.packs[m[1]] = !!b.enabled; return { ok: true }; }],
    ['POST', /^\/api\/me\/known$/, (m, b) => { db.me.recent = db.me.recent.filter(r => r.id !== b.id); db.me.known.unshift({ id: b.id, at: Date.now() }); return { ok: true }; }],
    ['DELETE', /^\/api\/me\/known\/(\w+)$/, (m, b) => {
      db.me.known = db.me.known.filter(k => k.id !== m[1]);
      if (b.restore_recent_at) { db.me.recent.push({ id: m[1], at: b.restore_recent_at }); db.me.recent.sort((x, y) => y.at - x.at); }
      return { ok: true };
    }],
    ['DELETE', /^\/api\/me\/devices\/(\w+)$/, m => { db.me.devices = db.me.devices.filter(d => d.id !== m[1]); return { ok: true }; }],
    ['POST', /^\/api\/link\/start$/, (m, b) => {
      db.me.devices.unshift({ id: 'd' + Date.now(), name: b.device || 'MacBook Pro', os: 'macOS 15.2', linked: Date.now(), last: Date.now() });
      return { code: Math.random().toString(36).slice(2, 10) };
    }],
    ['GET', /^\/api\/admin\/users$/, () => db.users],
    ['GET', /^\/api\/admin\/pipeline\/packs$/, () => db.adminPacks.map(packView)],
    ['POST', /^\/api\/admin\/pipeline\/packs$/, (m, b) => {
      const id = (b.name || 'goi').toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/đ/g, 'd').replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') + '-' + (Date.now() % 1000);
      const tr = {}; for (const l of b.targets) tr[l] = { done: 0, failed: 0 };
      const p = { id, name: b.name, status: 'draft', source_lang: b.source_lang, targets: b.targets, created: Date.now(),
        sources: b.source ? [{ name: b.source, licence: b.licence || 'Chưa ghi', url: '' }] : [], wordset: [],
        enrich: { pending: 0, done: 0, failed: 0 }, tr, failures: [] };
      db.adminPacks.unshift(p); return packView(p);
    }],
    ['GET', /^\/api\/admin\/pipeline\/packs\/([\w-]+)$/, m => { const p = db.adminPacks.find(x => x.id === m[1]); if (!p) fail('not_found', 404); return packView(p); }],
    ['PUT', /^\/api\/admin\/pipeline\/packs\/([\w-]+)\/status$/, (m, b) => { const p = db.adminPacks.find(x => x.id === m[1]); p.status = b.status; return packView(p); }],
    ['POST', /^\/api\/admin\/pipeline\/packs\/([\w-]+)\/words$/, (m, b) => {
      const p = db.adminPacks.find(x => x.id === m[1]); const have = new Set(p.wordset.map(w => w.toLowerCase()));
      let added = 0; for (const w of b.words) if (!have.has(w.toLowerCase())) { p.wordset.push(w); have.add(w.toLowerCase()); added++; }
      p.enrich.pending += added; return { added, pack: packView(p) };
    }],
    ['POST', /^\/api\/admin\/pipeline\/packs\/([\w-]+)\/run$/, (m, b) => {
      const p = db.adminPacks.find(x => x.id === m[1]); const k = jobKey(p.id, b.step);
      const j = db.jobs[k];
      if (!j || j.state === 'done') db.jobs[k] = { pack: p.id, step: b.step, state: 'running', batch: 1, inBatch: 0, last: Date.now() };
      else if (j.state === 'waiting_batch') { j.state = 'running'; j.inBatch = 0; j.last = Date.now(); j.nextAt = null; }
      return packView(p);
    }],
    ['GET', /^\/api\/admin\/pipeline\/providers$/, () => { advance(); return db.providers; }],
    ['PUT', /^\/api\/admin\/pipeline\/providers\/(\w+)$/, (m, b) => { const v = db.providers.find(x => x.id === m[1]); v.enabled = !!b.enabled; return v; }],
    ['GET', /^\/api\/admin\/pipeline\/packs\/([\w-]+)\/export\/(\w+)$/, m => {
      const p = db.adminPacks.find(x => x.id === m[1]), lang = m[2];
      const q = s => '"' + String(s).replace(/"/g, '""') + '"';
      const rows = [['word', 'lang', 'gloss', 'definition', 'example', 'source', 'reviewed'].join(',')];
      const full = new Map(WORDS.filter(w => w.pack === p.id).map(w => [w.word, w]));
      /* Words with sample content export it; words added in the demo export their headword with empty fields to fill in. */
      for (const word of p.wordset.slice(0, p.tr[lang].done)) {
        const w = full.get(word), t = w && w.tr[lang];
        rows.push((t ? [word, lang, t.gloss, t.def, t.ex, t.src, t.src === 'reviewed' ? 1 : 0] : [word, lang, '', '', '', 'azure', 0]).map(q).join(','));
      }
      return { filename: p.id + '-' + lang + '.csv', csv: rows.join('\n') + '\n' };
    }]
  ];

  const WhatsUpMock = {
    WORDS, PACKS,
    /** Set by the demo controls: 'network' | 'session' | 'server' fails the next request once. */
    failNext: null,
    /** Slow network: every request waits about two seconds, to show loading states. */
    slow: false,
    async request(method, path, body) {
      await sleep(this.slow ? 1800 + Math.random() * 600 : 280 + Math.random() * 420);
      const f = this.failNext;
      if (f) { this.failNext = null; if (this.onFailConsumed) this.onFailConsumed();
        if (f === 'network') fail('network', 0);
        if (f === 'session') fail('unauthorized', 401);
        fail('server_error', 500); }
      for (const [mth, re, fn] of routes) { const m = path.match(re); if (m && mth === method) return clone(fn(m, body || {})); }
      fail('not_found', 404);
    },
    /** Lets the demo show the "quota wait" state without draining real numbers. */
    drainProviders() { for (const v of db.providers) { v.used = Math.round(v.cap * THRESHOLD); v.exhausted_until = firstOfNextMonth(); v.last_error = 'Đã chạm ngưỡng 95%, tạm dừng tới đầu tháng sau'; } },
    resetProviders() { db.providers[0].used = 1214300; db.providers[0].exhausted_until = null; db.providers[0].last_error = null;
      db.providers[1].used = 431200; db.providers[1].exhausted_until = null; db.providers[1].last_error = null; }
  };
  window.WhatsUpMock = WhatsUpMock;
})();
