-- Tests for pack management (pack_create, pack_update, pack_info, pack_list),
-- the behaviour of pack_import, the kind label of vocab_tick, and the removal
-- of vocab_upsert. One case per shared fixture is in
-- pack_import_fixtures.test.sql. Runs with `supabase test db`.

begin;
create extension if not exists pgtap with schema extensions;

select plan(56);

-- Helpers ---------------------------------------------------------------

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
  update public.language_packs set status = 'published', source_lang = 'en', target_langs = '{vi}'
  where slug = 'english';
  delete from public.settings;
  insert into public.settings (key, value) values
    ('vocab_enabled', 'true'),
    ('vocab_interval_minutes', '60'),
    ('vocab_when_exhausted', '"rotate"'),
    ('vocab_priority', '"normal"'),
    ('vocab_item_ttl_seconds', '86400'),
    ('vocab_last_sent_at', 'null');
$$;

-- An import file for the English pack.
create function pg_temp.file(p_items jsonb, p_target text default 'vi') returns jsonb
language sql as $$
  select jsonb_build_object(
    'format', 'os-widget/pack-import@1', 'pack', 'english', 'source_lang', 'en',
    'target_lang', p_target, 'origin', 'Test list', 'items', p_items)
$$;

create function pg_temp.word_item(w text, gloss text default null) returns jsonb
language sql as $$
  select jsonb_build_object(
    'text', w, 'kind', 'word', 'ipa', '/' || w || '/', 'pos', 'noun',
    'meanings', jsonb_build_array(
      jsonb_build_object('definition', 'meaning of ' || w, 'examples', jsonb_build_array('One.'))),
    'translation', jsonb_build_object(
      'gloss', coalesce(gloss, 'bản dịch của ' || w),
      'meanings', jsonb_build_array(
        jsonb_build_object('definition', 'nghĩa của ' || w, 'examples', jsonb_build_array('Một.')))))
$$;

create function pg_temp.idiom_item(w text) returns jsonb
language sql as $$
  select jsonb_build_object(
    'text', w, 'kind', 'idiom', 'ipa', null, 'pos', null, 'audio_url', null, 'context', null,
    'meanings', jsonb_build_array(jsonb_build_object('definition', 'meaning of ' || w)),
    'translation', jsonb_build_object(
      'gloss', 'bản dịch của ' || w,
      'meanings', jsonb_build_array(jsonb_build_object('definition', 'nghĩa của ' || w))))
$$;

create function pg_temp.import(p_file jsonb, p_dry_run boolean default false) returns jsonb
language sql as $$
  select public.pack_import('english', p_file, p_dry_run)
$$;

create function pg_temp.counts(added int, updated int, unchanged int, reset int default 0,
                               dry_run boolean default false) returns jsonb
language sql as $$
  select jsonb_build_object('added', added, 'updated', updated, 'unchanged', unchanged,
                            'other_langs_reset', reset, 'dry_run', dry_run)
$$;

create function pg_temp.error_paths(result jsonb) returns text[]
language sql as $$
  select array(select e ->> 'path' from jsonb_array_elements(result -> 'errors') as e)
$$;

-- vocab_upsert is gone ------------------------------------------------------

select hasnt_function('public', 'vocab_upsert', array['text', 'jsonb'],
  'vocab_upsert no longer exists: import is the only writer of pack items');

-- Pack management -------------------------------------------------------------

select pg_temp.reset_state();
select is(
  public.pack_create('french', 'French', 'fr', '{vi,en}', '[{"name": "Own list"}]') - 'created_at' - 'updated_at',
  '{"slug": "french", "name": "French", "source_lang": "fr", "target_langs": ["vi", "en"],
    "status": "draft", "sources": [{"name": "Own list"}],
    "counts": {"words": {"pending": 0, "done": 0, "failed": 0, "total": 0},
               "translations": {"vi": {"pending": 0, "done": 0, "failed": 0},
                                "en": {"pending": 0, "done": 0, "failed": 0}}}}'::jsonb,
  'pack_create makes a draft pack and returns it with its counts'
);
select throws_ok(
  $$ select public.pack_create('french', 'Again', 'fr', '{vi}', '[]') $$, '23505', 'pack exists',
  'creating a pack with a taken slug fails with pack exists'
);
select throws_ok(
  $$ select public.pack_create('Bad Slug', 'Bad', 'fr', '{vi}', '[]') $$, '23514', null,
  'pack_create rejects a slug the table does not accept'
);
select is(public.pack_create('german', 'German', 'de', null, null) -> 'target_langs', '[]'::jsonb,
  'pack_create without target languages or sources stores empty lists');

select is(
  (select jsonb_agg(e ->> 'slug') from jsonb_array_elements(public.pack_list()) as e),
  '["english", "french", "german"]'::jsonb,
  'pack_list lists every pack by slug'
);
select is(
  (select e - 'counts' from jsonb_array_elements(public.pack_list()) as e where e ->> 'slug' = 'english'),
  '{"slug": "english", "name": "English", "source_lang": "en", "target_langs": ["vi"], "status": "published"}'::jsonb,
  'a pack_list entry carries slug, name, direction and status'
);
select ok((select bool_and(e ? 'counts') from jsonb_array_elements(public.pack_list()) as e),
  'every pack_list entry carries its counts');

select is(
  public.pack_update('french', '{"name": "Français", "target_langs": ["vi", "ja"], "status": "published",
                                 "sources": []}') - 'created_at' - 'updated_at' - 'counts',
  '{"slug": "french", "name": "Français", "source_lang": "fr", "target_langs": ["vi", "ja"],
    "status": "published", "sources": []}'::jsonb,
  'pack_update changes name, target_langs, status and sources'
);
select is(public.pack_update('french', '{"name": "French"}') -> 'target_langs', '["vi", "ja"]'::jsonb,
  'pack_update leaves the keys it is not given alone');
select throws_ok(
  $$ select public.pack_update('french', '{"source_lang": "de"}') $$, '22023', 'unknown key: source_lang',
  'pack_update refuses a key it may not change'
);
select throws_ok(
  $$ select public.pack_update('french', '{"target_langs": "vi"}') $$, '22023', null,
  'pack_update refuses target_langs that is not a list'
);
select throws_ok(
  $$ select public.pack_update('french', '{"status": "live"}') $$, '23514', null,
  'pack_update refuses a status the table does not accept'
);
select throws_ok(
  $$ select public.pack_update('nowhere', '{"name": "X"}') $$, 'P0002', null,
  'pack_update of an unknown pack fails'
);
select is(public.pack_info('nowhere'), null::jsonb, 'pack_info of an unknown pack is null');

-- Import: add, re-import, update ----------------------------------------------

select pg_temp.reset_state();
select is(
  pg_temp.import(pg_temp.file(jsonb_build_array(pg_temp.word_item('apple'), pg_temp.idiom_item('Break The Ice ')))),
  pg_temp.counts(2, 0, 0),
  'a valid file adds every item'
);
select is(
  (select entry from public.pack_words where word = 'apple'),
  -- The body the envelope (serde) writes for this word.
  '{"word":"apple","ipa":"/apple/","pos":"noun","audio_url":null,"meanings":[{"definition":"meaning of apple","examples":["One."]}],"context":null,"synonyms":[],"antonyms":[]}'::jsonb,
  'a word is stored the way the envelope writes it: no kind key, null audio_url and context'
);
select is(
  (select entry from public.pack_words where word = 'break the ice'),
  -- The body the envelope (serde) writes for this idiom.
  '{"word":"Break The Ice","kind":"idiom","audio_url":null,"meanings":[{"definition":"meaning of Break The Ice ","examples":[]}],"context":null,"synonyms":[],"antonyms":[]}'::jsonb,
  'an idiom keeps its kind, leaves out ipa and pos, and is keyed by its trimmed lower-cased text'
);
select is(
  public.pack_import_entry(pg_temp.word_item('serendipity') || '{"audio_url": "https://example.com/s.mp3",
    "context": "Pure serendipity.", "synonyms": ["chance"], "antonyms": ["misfortune"]}'),
  -- The body the envelope (serde) writes for this word.
  '{"word":"serendipity","ipa":"/serendipity/","pos":"noun","audio_url":"https://example.com/s.mp3","meanings":[{"definition":"meaning of serendipity","examples":["One."]}],"context":"Pure serendipity.","synonyms":["chance"],"antonyms":["misfortune"]}'::jsonb,
  'a word with every optional field is stored the way the envelope writes it'
);
select results_eq(
  $$ select origin, enrich_status, enrich_error from public.pack_words order by word $$,
  $$ values ('Test list'::text, 'done'::text, null::text), ('Test list', 'done', null) $$,
  'imported items are done and carry the origin of the file'
);
select results_eq(
  $$ select word, lang, status, gloss, provider, error, reviewed_fields
     from public.pack_word_translations order by word $$,
  $$ values ('apple'::text, 'vi'::text, 'done'::text, 'bản dịch của apple'::text, null::text, null::text, '{}'::text[]),
            ('break the ice', 'vi', 'done', 'bản dịch của Break The Ice ', null, null, '{}') $$,
  'each translation is stored done, in the target language, without provider'
);
select is(
  (select meanings from public.pack_word_translations where word = 'apple'),
  '[{"definition": "nghĩa của apple", "examples": ["Một."]}]'::jsonb,
  'the translated meanings are stored'
);

select is(
  pg_temp.import(pg_temp.file(jsonb_build_array(pg_temp.word_item('apple'), pg_temp.idiom_item('Break The Ice ')))),
  pg_temp.counts(0, 0, 2),
  're-importing the same file changes nothing'
);

-- Mark the rows so a rewrite would show.
update public.pack_word_translations set reviewed_fields = '{gloss}';
update public.pack_words set enrich_error = 'marker';
select is(
  pg_temp.import(pg_temp.file(jsonb_build_array(pg_temp.word_item('apple', 'quả táo'),
                                                pg_temp.idiom_item('Break The Ice ')))),
  pg_temp.counts(0, 1, 1),
  'editing one translation updates that item alone'
);
select results_eq(
  $$ select word, gloss, reviewed_fields from public.pack_word_translations order by word $$,
  $$ values ('apple'::text, 'quả táo'::text, '{}'::text[]), ('break the ice', 'bản dịch của Break The Ice ', '{gloss}') $$,
  'the edited translation is rewritten and the unchanged one is left alone'
);
select is(
  (select count(*) from public.pack_words where enrich_error = 'marker'), 2::bigint,
  'an edited translation leaves the entry row untouched'
);

-- An item the envelope stored before kinds existed (no kind key, null
-- audio_url and context) compares equal.
select pg_temp.reset_state();
insert into public.pack_words (pack_id, word, entry, origin, enrich_status)
values (pg_temp.english(), 'apple',
        '{"word":"apple","ipa":"/apple/","pos":"noun","audio_url":null,"meanings":[{"definition":"meaning of apple","examples":["One."]}],"context":null,"synonyms":[],"antonyms":[]}',
        'ingest', 'done');
insert into public.pack_word_translations (pack_id, word, lang, status, gloss, meanings)
values (pg_temp.english(), 'apple', 'vi', 'done', 'bản dịch của apple',
        '[{"definition": "nghĩa của apple", "examples": ["Một."]}]');
select is(pg_temp.import(pg_temp.file(jsonb_build_array(pg_temp.word_item('apple')))), pg_temp.counts(0, 0, 1),
  'importing an item equal to a stored body from before kinds reports it unchanged');
select is((select origin from public.pack_words), 'ingest', 'an unchanged item keeps its origin');

update public.pack_word_translations set provider = 'azure';
select is(pg_temp.import(pg_temp.file(jsonb_build_array(pg_temp.word_item('apple')))), pg_temp.counts(0, 1, 0),
  'a machine translation with the same text is replaced by the file''s');
select is((select provider from public.pack_word_translations), null::text,
  'the imported translation has no provider');

-- Items of the pack missing from the file stay.
select is(pg_temp.import(pg_temp.file(jsonb_build_array(pg_temp.word_item('pear')))), pg_temp.counts(1, 0, 0),
  'a file with a new item adds it');
select is((select count(*) from public.pack_words), 2::bigint,
  'an item absent from the file is left alone');

-- A word waiting for enrichment is completed by the import.
insert into public.pack_words (pack_id, word, origin) values (pg_temp.english(), 'plum', 'pipeline');
select is(pg_temp.import(pg_temp.file(jsonb_build_array(pg_temp.word_item('plum')))), pg_temp.counts(0, 1, 0),
  'a pending word in the file is updated');
select results_eq(
  $$ select enrich_status, entry ->> 'word' from public.pack_words where word = 'plum' $$,
  $$ values ('done'::text, 'plum'::text) $$,
  'the pending word gets its entry and becomes done'
);

-- Two target languages: a changed entry resets the other language.
select pg_temp.reset_state();
update public.language_packs set target_langs = '{vi,ja}' where slug = 'english';
select pg_temp.import(pg_temp.file(jsonb_build_array(pg_temp.word_item('apple'), pg_temp.word_item('pear'))));
select pg_temp.import(pg_temp.file(jsonb_build_array(pg_temp.word_item('apple'), pg_temp.word_item('pear')), 'ja'));
select is(
  pg_temp.import(pg_temp.file(jsonb_build_array(
    jsonb_set(pg_temp.word_item('apple'), '{meanings,0,definition}', '"a round fruit"'),
    pg_temp.word_item('pear')))),
  pg_temp.counts(0, 1, 1, 1),
  'editing one definition updates the item and counts the other language reset'
);
select results_eq(
  $$ select word, lang, status from public.pack_word_translations order by word, lang $$,
  $$ values ('apple'::text, 'ja'::text, 'pending'::text), ('apple', 'vi', 'done'),
            ('pear', 'ja', 'done'), ('pear', 'vi', 'done') $$,
  'the other language of the changed item goes back to pending; the imported one stays done'
);
select is((select entry #>> '{meanings,0,definition}' from public.pack_words where word = 'apple'),
  'a round fruit', 'the changed entry is stored');
select is(
  pg_temp.import(pg_temp.file(jsonb_build_array(
    jsonb_set(pg_temp.word_item('apple'), '{meanings,0,definition}', '"a red fruit"'),
    pg_temp.word_item('pear')))) ->> 'other_langs_reset',
  '0',
  'a translation already pending is not counted as reset again'
);

-- Dry run -----------------------------------------------------------------------

select pg_temp.reset_state();
select pg_temp.import(pg_temp.file(jsonb_build_array(pg_temp.word_item('apple'))));
select is(
  pg_temp.import(pg_temp.file(jsonb_build_array(pg_temp.word_item('apple', 'táo'), pg_temp.word_item('pear'))), true),
  pg_temp.counts(1, 1, 0, 0, true),
  'a dry run reports what an import would do'
);
select results_eq(
  $$ select w.word, t.gloss from public.pack_words as w
     join public.pack_word_translations as t using (pack_id, word) $$,
  $$ values ('apple'::text, 'bản dịch của apple'::text) $$,
  'a dry run writes nothing'
);

-- Errors ------------------------------------------------------------------------

select pg_temp.reset_state();
select is(
  pg_temp.error_paths(pg_temp.import(pg_temp.file(jsonb_build_array(
    pg_temp.word_item('apple') - 'ipa',
    pg_temp.word_item('pear'),
    jsonb_set(pg_temp.idiom_item('kick the bucket'), '{translation,gloss}', '" "'),
    pg_temp.word_item('Apple'))))),
  '{items[0].ipa, items[2].translation.gloss, items[3].text}'::text[],
  'every bad item is reported, each at its path'
);
select is((select count(*) from public.pack_words), 0::bigint, 'a file with a bad item writes nothing');
select is(
  pg_temp.import(pg_temp.file(jsonb_build_array(pg_temp.word_item('apple'), pg_temp.word_item('apple ')))) #> '{errors,0}',
  '{"path": "items[1].text", "message": "repeats the text of items[0]"}'::jsonb,
  'a repeated text names the item it repeats'
);

select is(
  (select jsonb_array_length(r -> 'errors') || '/' || (r ->> 'more')
   from pg_temp.import(pg_temp.file(
     (select jsonb_agg(pg_temp.word_item('w' || i) - 'pos' - 'ipa') from generate_series(1, 150) as i))) as r),
  '200/100',
  'at most 200 errors are returned and more counts the rest'
);
select ok(
  not (pg_temp.import(pg_temp.file(jsonb_build_array(pg_temp.word_item('apple') - 'ipa'))) ? 'more'),
  'more is left out when every error is returned'
);

select is(
  pg_temp.error_paths(public.pack_import('nowhere', pg_temp.file(jsonb_build_array(pg_temp.word_item('apple'))), false)),
  '{pack}'::text[],
  'an import into an unknown pack is rejected at pack'
);
select public.pack_create('french', 'French', 'en', '{vi}', '[]');
select is(
  public.pack_import('french', pg_temp.file(jsonb_build_array(pg_temp.word_item('apple'))), false) #>> '{errors,0,path}',
  'pack',
  'a file must name the pack it is imported into'
);
select is(
  pg_temp.error_paths(pg_temp.import('[]'::jsonb)), '{""}'::text[],
  'a file that is not a JSON object is rejected'
);
update public.language_packs set target_langs = '{}' where slug = 'english';
select is(
  pg_temp.import(pg_temp.file(jsonb_build_array(pg_temp.word_item('apple')))) #> '{errors,0}',
  '{"path": "target_lang", "message": "must be one of the target languages of the pack: none yet"}'::jsonb,
  'a pack without target languages takes no file'
);

-- Idioms reach the cards ----------------------------------------------------------

select pg_temp.reset_state();
select pg_temp.import(pg_temp.file(jsonb_build_array(pg_temp.idiom_item('spill the beans'))));
select is(
  public.pack_word_body(pg_temp.english(), 'spill the beans'),
  '{"word": "spill the beans", "kind": "idiom", "audio_url": null, "context": null, "synonyms": [], "antonyms": [],
    "meanings": [{"definition": "meaning of spill the beans", "examples": []}],
    "translations": {"vi": {"gloss": "bản dịch của spill the beans",
                            "meanings": [{"definition": "nghĩa của spill the beans", "examples": []}]}}}'::jsonb,
  'pack_word_body returns an idiom without ipa or pos, with its translation'
);
select is(public.vocab_tick() ->> 'status', 'sent', 'vocab_tick sends an idiom without pos');
select is((select summary from public.items), '(idiom) meaning of spill the beans',
  'the item summary of an idiom without pos is labelled by its kind');

select pg_temp.reset_state();
select pg_temp.import(pg_temp.file(jsonb_build_array(
  pg_temp.idiom_item('give up') || '{"kind": "phrase", "pos": "verb"}')));
select public.vocab_tick();
select is((select summary from public.items), '(verb) meaning of give up',
  'a phrase that gives pos is labelled by its pos');

-- Permissions ---------------------------------------------------------------------

select ok(
  not exists (
    select 1 from pg_proc as f
    join pg_namespace as n on n.oid = f.pronamespace
    where n.nspname = 'public'
      and (f.proname like 'pack\_import%' or f.proname in ('pack_info', 'pack_list', 'pack_create', 'pack_update'))
      and (has_function_privilege('anon', f.oid, 'execute')
           or has_function_privilege('authenticated', f.oid, 'execute')
           or not has_function_privilege('service_role', f.oid, 'execute'))),
  'only the service role can execute the pack and import functions'
);

set local role anon;
select throws_ok($$ select public.pack_import('english', '{}', true) $$, '42501', null,
  'anon is refused pack_import');
reset role;

-- Called the way the Worker calls it: as the service role through PostgREST.
select pg_temp.reset_state();
set local role service_role;
select is(public.pack_import('english', pg_temp.file(jsonb_build_array(pg_temp.word_item('apple'))), false),
  pg_temp.counts(1, 0, 0), 'the service role can run an import');
reset role;

select * from finish();
rollback;
