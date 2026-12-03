-- Tests for the language pack tables, pack_word_body, pack_counts, and the
-- pack rules of vocab_upsert and vocab_tick. The behaviour vocab sending had
-- before packs is covered by vocab_tick.test.sql. Runs with `supabase test db`.

begin;
create extension if not exists pgtap with schema extensions;

select plan(51);

-- Helpers ---------------------------------------------------------------

create function pg_temp.entry(w text, ctx text default null) returns jsonb
language sql as $$
  select jsonb_strip_nulls(jsonb_build_object(
    'word', w,
    'ipa', '/' || w || '/',
    'pos', 'noun',
    'meanings', jsonb_build_array(
      jsonb_build_object('definition', 'first meaning of ' || w,
                         'examples', jsonb_build_array('One.', 'Two.')),
      jsonb_build_object('definition', 'second meaning of ' || w,
                         'examples', jsonb_build_array('Three.'))),
    'context', ctx,
    'synonyms', '[]'::jsonb,
    'antonyms', '[]'::jsonb
  ))
$$;

create function pg_temp.english() returns uuid
language sql as $$
  select id from public.language_packs where slug = 'english'
$$;

create function pg_temp.reset_state() returns void
language sql as $$
  delete from public.events;
  delete from public.items;
  delete from public.pack_words;
  delete from public.language_packs where slug <> 'english';
  update public.language_packs set status = 'published', target_langs = '{vi}' where slug = 'english';
  delete from public.settings;
  insert into public.settings (key, value) values
    ('vocab_enabled', 'true'),
    ('vocab_interval_minutes', '60'),
    ('vocab_when_exhausted', '"rotate"'),
    ('vocab_priority', '"normal"'),
    ('vocab_item_ttl_seconds', '86400'),
    ('vocab_last_sent_at', 'null');
$$;

create function pg_temp.add_pack(p_slug text, p_status text, p_langs text[] default '{vi}') returns uuid
language sql as $$
  insert into public.language_packs (slug, name, source_lang, target_langs, status)
  values (p_slug, initcap(p_slug), 'en', p_langs, p_status)
  returning id
$$;

create function pg_temp.add_word(p_pack uuid, w text, p_status text default 'done') returns void
language sql as $$
  insert into public.pack_words (pack_id, word, entry, origin, enrich_status)
  values (p_pack, w, case when p_status = 'done' then pg_temp.entry(w) end, 'test', p_status)
$$;

create function pg_temp.vi_meanings(w text) returns jsonb
language sql as $$
  select jsonb_build_array(
    jsonb_build_object('definition', 'nghĩa thứ nhất của ' || w, 'examples', jsonb_build_array('Một.', 'Hai.')),
    jsonb_build_object('definition', 'nghĩa thứ hai của ' || w, 'examples', jsonb_build_array('Ba.')))
$$;

create function pg_temp.add_translation(p_pack uuid, w text, p_lang text, p_status text,
                                        p_provider text default 'azure') returns void
language sql as $$
  insert into public.pack_word_translations (pack_id, word, lang, status, gloss, meanings, provider)
  values (p_pack, w, p_lang, p_status,
          case when p_status = 'done' then 'bản dịch của ' || w end,
          case when p_status = 'done' then pg_temp.vi_meanings(w) end,
          case when p_status = 'done' then p_provider end)
$$;

-- The seeded pack -----------------------------------------------------------

select results_eq(
  $$ select name, source_lang, target_langs, status, sources from public.language_packs $$,
  $$ values ('English'::text, 'en'::text, '{vi}'::text[], 'published'::text,
             '[{"name": "Free Dictionary API (Wiktionary)", "url": "https://dictionaryapi.dev",
                "license": "CC BY-SA 3.0 (API response); Wiktionary text CC BY-SA 4.0"}]'::jsonb) $$,
  'the migration seeds one published English pack translated into Vietnamese'
);
select is(to_regclass('public.vocab_words'), null, 'vocab_words no longer exists');

-- Constraints -------------------------------------------------------------

select pg_temp.reset_state();

select throws_ok(
  $$ select pg_temp.add_pack('Bad Slug', 'draft') $$, '23514', null,
  'a slug must be lower-case letters, digits and dashes'
);
select throws_ok(
  $$ select pg_temp.add_pack('bad-lang', 'draft', '{vi,VIE}') $$, '23514', null,
  'every target language is a 2 or 3 letter lower-case code'
);
select throws_ok(
  $$ select pg_temp.add_pack('null-lang', 'draft', array['vi', null]) $$, '23514', null,
  'a target language cannot be null'
);
select lives_ok(
  $$ select pg_temp.add_pack('no-langs', 'draft', '{}') $$,
  'a pack may have no target language yet'
);
select throws_ok(
  $$ insert into public.language_packs (slug, name, source_lang, status)
     values ('bad-status', 'Bad', 'en', 'live') $$, '23514', null,
  'a pack status is draft or published'
);
select throws_ok(
  $$ insert into public.pack_words (pack_id, word, origin, enrich_status)
     values (pg_temp.english(), 'empty', 'test', 'done') $$, '23514', null,
  'a done word must have an entry'
);
select lives_ok(
  $$ select pg_temp.add_word(pg_temp.english(), 'later', 'pending') $$,
  'a pending word may have no entry yet'
);
select pg_temp.add_word(pg_temp.english(), 'apple');
select throws_ok(
  $$ insert into public.pack_word_translations (pack_id, word, lang, status, meanings)
     values (pg_temp.english(), 'apple', 'vi', 'done', '[]') $$, '23514', null,
  'a done translation must have a gloss'
);
select throws_ok(
  $$ select pg_temp.add_translation(pg_temp.english(), 'apple', 'Vietnamese', 'pending') $$, '23514', null,
  'a translation language is a 2 or 3 letter lower-case code'
);
select throws_ok(
  $$ select pg_temp.add_translation(pg_temp.english(), 'missing', 'vi', 'pending') $$, '23503', null,
  'a translation needs its word'
);

select pg_temp.reset_state();
create temp table doomed as select pg_temp.add_pack('doomed', 'draft') as id;
select pg_temp.add_word((select id from doomed), 'apple');
select pg_temp.add_translation((select id from doomed), 'apple', 'vi', 'done');
delete from public.language_packs where id = (select id from doomed);
select is((select count(*) from public.pack_words where pack_id = (select id from doomed)), 0::bigint,
  'deleting a pack deletes its words');
select is((select count(*) from public.pack_word_translations where pack_id = (select id from doomed)), 0::bigint,
  'deleting a pack deletes the translations of its words');

-- pack_word_body ------------------------------------------------------------

select pg_temp.reset_state();
select pg_temp.add_word(pg_temp.english(), 'apple');
select is(public.pack_word_body(pg_temp.english(), 'apple'), pg_temp.entry('apple'),
  'a word without translation has the stored entry as its body');
select ok(not public.pack_word_body(pg_temp.english(), 'apple') ? 'translations',
  'a word without translation has no translations key');

select pg_temp.add_translation(pg_temp.english(), 'apple', 'vi', 'done');
select is(
  public.pack_word_body(pg_temp.english(), 'apple') -> 'translations',
  jsonb_build_object('vi', jsonb_build_object(
    'gloss', 'bản dịch của apple', 'meanings', pg_temp.vi_meanings('apple'), 'provider', 'azure')),
  'a done translation in a target language is in the body'
);
select is(public.pack_word_body(pg_temp.english(), 'apple') - 'translations', pg_temp.entry('apple'),
  'the rest of the body is the stored entry');

update public.pack_word_translations set provider = null;
select ok(not public.pack_word_body(pg_temp.english(), 'apple') #> '{translations,vi}' ? 'provider',
  'a translation without provider has no provider key');

update public.pack_word_translations set status = 'pending';
select ok(not public.pack_word_body(pg_temp.english(), 'apple') ? 'translations',
  'a pending translation is not in the body');

select pg_temp.add_translation(pg_temp.english(), 'apple', 'es', 'done');
select ok(not public.pack_word_body(pg_temp.english(), 'apple') ? 'translations',
  'a done translation in a language outside target_langs is not in the body');

update public.pack_words
  set entry = entry || '{"translations": {"fr": {"gloss": "smuggled", "meanings": []}}}'
  where word = 'apple';
select ok(not public.pack_word_body(pg_temp.english(), 'apple') ? 'translations',
  'a translations key stored inside entry never reaches the body');

select is(public.pack_word_body(pg_temp.english(), 'unknown'), null::jsonb,
  'an unknown word has no body');

-- vocab_upsert --------------------------------------------------------------

select pg_temp.reset_state();
select public.vocab_upsert('test', jsonb_build_array(
  pg_temp.entry('pear') || '{"translations": {"vi": {"gloss": "lê", "meanings": []}}}'));
select ok(not (select entry from public.pack_words where word = 'pear') ? 'translations',
  'upsert never stores a translations key');
select is((select pack_id from public.pack_words where word = 'pear'), pg_temp.english(),
  'upsert writes into the English pack');

select pg_temp.add_translation(pg_temp.english(), 'pear', 'vi', 'done');
update public.pack_word_translations
  set reviewed_fields = '{gloss, meanings[0].definition, meanings[0].examples[1], meanings[1].definition, nonsense}';

select public.vocab_upsert('again', jsonb_build_array(
  pg_temp.entry('pear') || '{"translations": {"vi": {"gloss": "khác", "meanings": []}}}'));
select results_eq(
  $$ select status, reviewed_fields from public.pack_word_translations $$,
  $$ values ('done'::text, '{gloss, meanings[0].definition, meanings[0].examples[1], meanings[1].definition, nonsense}'::text[]) $$,
  'an upsert that leaves the entry unchanged leaves its translations alone'
);

-- The new entry has one meaning with one example.
select public.vocab_upsert('test', jsonb_build_array(
  pg_temp.entry('pear') || '{"meanings": [{"definition": "a fruit", "examples": ["A ripe pear."]}]}'));
select results_eq(
  $$ select status, reviewed_fields from public.pack_word_translations $$,
  $$ values ('pending'::text, '{gloss, meanings[0].definition}'::text[]) $$,
  'a changed entry sends its translations back to pending and drops reviewed paths it no longer has'
);
select is((select gloss from public.pack_word_translations), 'bản dịch của pear',
  'a translation sent back to pending keeps its text until it is redone');

select pg_temp.add_word(pg_temp.english(), 'plum', 'pending');
select public.vocab_upsert('test', jsonb_build_array(pg_temp.entry('plum')));
select results_eq(
  $$ select enrich_status, entry from public.pack_words where word = 'plum' $$,
  $$ values ('done'::text, pg_temp.entry('plum')) $$,
  'upserting a word that waits for enrichment stores its entry as done'
);

-- The same rules hold for a writer that is not vocab_upsert.
select pg_temp.reset_state();
insert into public.pack_words (pack_id, word, entry, origin, enrich_status)
values (pg_temp.english(), 'fig',
        pg_temp.entry('fig') || '{"translations": {"vi": {"gloss": "sung", "meanings": []}}}', 'pipeline', 'done');
select is((select entry from public.pack_words where word = 'fig'), pg_temp.entry('fig'),
  'a direct insert never stores a translations key');
select pg_temp.add_translation(pg_temp.english(), 'fig', 'vi', 'done');
update public.pack_word_translations set reviewed_fields = '{gloss, meanings[1].definition}';
update public.pack_words set entry = entry || '{"meanings": [{"definition": "a fruit", "examples": []}]}'
  where word = 'fig';
select results_eq(
  $$ select status, reviewed_fields from public.pack_word_translations $$,
  $$ values ('pending'::text, '{gloss}'::text[]) $$,
  'a direct update that changes the entry also resets its translations'
);

-- pack_counts ---------------------------------------------------------------

select pg_temp.reset_state();
select pg_temp.add_word(pg_temp.english(), 'apple');
select pg_temp.add_word(pg_temp.english(), 'pear');
select pg_temp.add_word(pg_temp.english(), 'plum', 'pending');
select pg_temp.add_word(pg_temp.english(), 'fig', 'failed');
select pg_temp.add_translation(pg_temp.english(), 'apple', 'vi', 'done');
select pg_temp.add_translation(pg_temp.english(), 'pear', 'vi', 'failed');
select pg_temp.add_translation(pg_temp.english(), 'apple', 'es', 'pending');
select is(
  public.pack_counts(pg_temp.english()),
  '{"words": {"pending": 1, "done": 2, "failed": 1, "total": 4},
    "translations": {"vi": {"pending": 0, "done": 1, "failed": 1},
                     "es": {"pending": 1, "done": 0, "failed": 0}}}'::jsonb,
  'pack_counts counts words per status and translations per language and status'
);
create temp table fresh as select pg_temp.add_pack('fresh', 'draft', '{vi,ja}') as id;
select is(
  public.pack_counts((select id from fresh)),
  '{"words": {"pending": 0, "done": 0, "failed": 0, "total": 0},
    "translations": {"vi": {"pending": 0, "done": 0, "failed": 0},
                     "ja": {"pending": 0, "done": 0, "failed": 0}}}'::jsonb,
  'an empty pack reports zero for every status and target language'
);
select is(public.pack_counts(gen_random_uuid()), null::jsonb, 'an unknown pack has no counts');

-- vocab_tick ----------------------------------------------------------------

select pg_temp.reset_state();
select pg_temp.add_word(pg_temp.add_pack('drafty', 'draft'), 'apple');
select pg_temp.add_word(pg_temp.english(), 'pear', 'pending');
select is(public.vocab_tick() ->> 'status', 'empty',
  'words of a draft pack and words not enriched yet are never sent');
select is((select count(*) from public.items), 0::bigint, 'nothing is sent from them');

select pg_temp.reset_state();
select pg_temp.add_word(pg_temp.english(), 'apple');
select pg_temp.add_translation(pg_temp.english(), 'apple', 'vi', 'done');
select is(public.vocab_tick() ->> 'status', 'sent', 'a done word of a published pack is sent');
select is((select body from public.items), public.pack_word_body(pg_temp.english(), 'apple'),
  'the item body is pack_word_body');
select is((select body #>> '{translations,vi,gloss}' from public.items), 'bản dịch của apple',
  'the item carries the done translation');

-- Rotation clears sent_at only in published packs.
select pg_temp.reset_state();
create temp table draft_pack as select pg_temp.add_pack('drafty', 'draft') as id;
select pg_temp.add_word((select id from draft_pack), 'kiwi');
select pg_temp.add_word(pg_temp.english(), 'apple');
select pg_temp.add_word(pg_temp.english(), 'pear');
update public.pack_words set sent_at = now() - interval '2 hours';
select is(public.vocab_tick() -> 'rotated', 'true'::jsonb, 'all published words sent starts a new round');
select isnt((select sent_at from public.pack_words where word = 'kiwi'), null::timestamptz,
  'a rotation leaves the words of a draft pack alone');

-- The same word in two published packs is two words: the one sent last is
-- not resent, the other one is.
select pg_temp.reset_state();
create temp table second_pack as select pg_temp.add_pack('second', 'published') as id;
select pg_temp.add_word(pg_temp.english(), 'apple');
select pg_temp.add_word((select id from second_pack), 'apple');
update public.pack_words set sent_at = now() - interval '3 hours' where pack_id = (select id from second_pack);
update public.pack_words set sent_at = now() - interval '1 hour' where pack_id = pg_temp.english();
select is(public.vocab_tick() ->> 'word', 'apple', 'a rotation can send a word that another pack just sent');
select results_eq(
  $$ select p.slug, w.sent_at from public.pack_words as w
     join public.language_packs as p on p.id = w.pack_id order by p.slug $$,
  $$ values ('english'::text, null::timestamptz), ('second'::text, now()) $$,
  'the rotation picked the word of the other pack, not the one sent last'
);

-- Permissions -------------------------------------------------------------

select ok(
  not has_table_privilege('anon', 'public.language_packs', 'select, insert, update, delete')
  and not has_table_privilege('authenticated', 'public.language_packs', 'select, insert, update, delete'),
  'anon and authenticated have no privilege on language_packs'
);
select ok(
  not has_table_privilege('anon', 'public.pack_words', 'select, insert, update, delete')
  and not has_table_privilege('authenticated', 'public.pack_words', 'select, insert, update, delete'),
  'anon and authenticated have no privilege on pack_words'
);
select ok(
  not has_table_privilege('anon', 'public.pack_word_translations', 'select, insert, update, delete')
  and not has_table_privilege('authenticated', 'public.pack_word_translations', 'select, insert, update, delete'),
  'anon and authenticated have no privilege on pack_word_translations'
);
select ok(
  not has_function_privilege('anon', 'public.pack_word_body(uuid, text)', 'execute')
  and not has_function_privilege('authenticated', 'public.pack_word_body(uuid, text)', 'execute')
  and not has_function_privilege('anon', 'public.pack_counts(uuid)', 'execute')
  and not has_function_privilege('authenticated', 'public.pack_counts(uuid)', 'execute'),
  'anon and authenticated cannot execute pack_word_body or pack_counts'
);
select ok(
  has_function_privilege('service_role', 'public.pack_word_body(uuid, text)', 'execute')
  and has_function_privilege('service_role', 'public.pack_counts(uuid)', 'execute'),
  'the service role can execute pack_word_body and pack_counts'
);

set local role anon;
select throws_ok($$ select count(*) from public.language_packs $$, '42501', null,
  'anon cannot read language_packs');
select throws_ok($$ select count(*) from public.pack_word_translations $$, '42501', null,
  'anon cannot read pack_word_translations');
select throws_ok($$ select public.pack_word_body(gen_random_uuid(), 'x') $$, '42501', null,
  'anon is refused pack_word_body');
reset role;

select * from finish();
rollback;
