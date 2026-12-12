-- Pack management and pack import: the owner creates packs and imports files
-- of pre-translated items (docs/pack-import-format.md) into them. pack_import
-- is the one validator of the import format: the CLI and the Worker only
-- convert and forward the file, and show the errors returned here.
--
-- Import becomes the only writer of pack items, so vocab_upsert (the writer of
-- POST /vocab/words) is dropped at the end. vocab_tick changes only in the
-- summary of an item without a part of speech.
--
-- Rollback: supabase/rollback/20261213000000_pack_import.down.sql.

-- Pack management -----------------------------------------------------------

-- One pack as the admin sees it, with its progress. Null for an unknown slug.
create function pack_info(p_slug text) returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select jsonb_build_object(
    'slug', p.slug,
    'name', p.name,
    'source_lang', p.source_lang,
    'target_langs', to_jsonb(p.target_langs),
    'status', p.status,
    'sources', p.sources,
    'created_at', p.created_at,
    'updated_at', p.updated_at,
    'counts', public.pack_counts(p.id)
  )
  from public.language_packs as p
  where p.slug = p_slug;
$$;

-- Every pack, ordered by slug: [{slug, name, source_lang, target_langs, status, counts}].
create function pack_list() returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'slug', p.slug,
           'name', p.name,
           'source_lang', p.source_lang,
           'target_langs', to_jsonb(p.target_langs),
           'status', p.status,
           'counts', public.pack_counts(p.id))
         order by p.slug), '[]'::jsonb)
  from public.language_packs as p;
$$;

-- Creates a draft pack and returns it as pack_info does. A slug that is taken
-- raises "pack exists" (23505); the table checks reject a bad slug, name or
-- language code (23514).
create function pack_create(p_slug text, p_name text, p_source_lang text,
                            p_target_langs text[], p_sources jsonb) returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if exists (select 1 from public.language_packs as p where p.slug = p_slug) then
    raise exception 'pack exists' using errcode = '23505';
  end if;

  insert into public.language_packs (slug, name, source_lang, target_langs, status, sources)
  values (p_slug, p_name, p_source_lang, coalesce(p_target_langs, '{}'), 'draft',
          coalesce(p_sources, '[]'::jsonb));

  return public.pack_info(p_slug);
end;
$$;

-- Changes the keys of p_patch, which may only be name, target_langs, status and
-- sources, and returns the pack as pack_info does. An unknown key or a value of
-- the wrong JSON type raises 22023 and changes nothing; an unknown pack raises
-- P0002.
create function pack_update(p_slug text, p_patch jsonb) returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  k      text;
  langs  text[];
begin
  if p_patch is null or jsonb_typeof(p_patch) <> 'object' then
    raise exception 'the patch must be a JSON object' using errcode = '22023';
  end if;

  for k in select jsonb_object_keys(p_patch) loop
    if k not in ('name', 'target_langs', 'status', 'sources') then
      raise exception 'unknown key: %', k using errcode = '22023';
    end if;
  end loop;

  if p_patch ? 'name' and jsonb_typeof(p_patch -> 'name') <> 'string' then
    raise exception 'name must be a string' using errcode = '22023';
  end if;
  if p_patch ? 'status' and jsonb_typeof(p_patch -> 'status') <> 'string' then
    raise exception 'status must be a string' using errcode = '22023';
  end if;
  if p_patch ? 'target_langs' then
    if jsonb_typeof(p_patch -> 'target_langs') <> 'array'
       or exists (select 1 from jsonb_array_elements(p_patch -> 'target_langs') as e
                  where jsonb_typeof(e) <> 'string') then
      raise exception 'target_langs must be a list of language codes' using errcode = '22023';
    end if;
    langs := array(select jsonb_array_elements_text(p_patch -> 'target_langs'));
  end if;

  update public.language_packs as p
  set name         = case when p_patch ? 'name' then p_patch ->> 'name' else p.name end,
      status       = case when p_patch ? 'status' then p_patch ->> 'status' else p.status end,
      target_langs = case when p_patch ? 'target_langs' then langs else p.target_langs end,
      sources      = case when p_patch ? 'sources' then p_patch -> 'sources' else p.sources end,
      updated_at   = now()
  where p.slug = p_slug;

  if not found then
    raise exception 'no pack has the slug %', p_slug using errcode = 'P0002';
  end if;

  return public.pack_info(p_slug);
end;
$$;

-- Import validation ---------------------------------------------------------
--
-- Every check returns a JSON array of errors [{"path", "message"}], empty when
-- the value is valid. A path names the field the way the import format does,
-- such as items[3].translation.meanings[0].examples.

-- Errors of a string field. p_value is null when the key is absent. A required
-- field must be present and not null; an optional one may be either.
create function pack_import_string_errors(p_value jsonb, p_path text, p_required boolean,
                                          p_one_line boolean default false,
                                          p_max_length integer default null,
                                          p_blank_ok boolean default false) returns jsonb
language plpgsql
immutable
security invoker
set search_path = ''
as $$
declare
  s  text;
begin
  if p_value is null or jsonb_typeof(p_value) = 'null' then
    if p_required then
      return jsonb_build_array(jsonb_build_object('path', p_path, 'message', 'is required'));
    end if;
    return '[]';
  end if;
  if jsonb_typeof(p_value) <> 'string' then
    return jsonb_build_array(jsonb_build_object('path', p_path, 'message', 'must be a string'));
  end if;
  s := p_value #>> '{}';
  if not p_blank_ok and s !~ '\S' then
    return jsonb_build_array(jsonb_build_object('path', p_path, 'message', 'must not be blank'));
  end if;
  if p_one_line and s ~ '[\n\r]' then
    return jsonb_build_array(jsonb_build_object('path', p_path, 'message', 'must be a single line'));
  end if;
  if p_max_length is not null and char_length(s) > p_max_length then
    return jsonb_build_array(jsonb_build_object(
      'path', p_path, 'message', format('must have at most %s characters', p_max_length)));
  end if;
  return '[]';
end;
$$;

-- Errors of an optional list of non-blank strings (synonyms, antonyms, examples).
create function pack_import_list_errors(p_value jsonb, p_path text) returns jsonb
language plpgsql
immutable
security invoker
set search_path = ''
as $$
declare
  errs  jsonb := '[]';
  e     jsonb;
  i     bigint;
begin
  if p_value is null then
    return errs;
  end if;
  if jsonb_typeof(p_value) <> 'array' then
    return jsonb_build_array(jsonb_build_object('path', p_path, 'message', 'must be a list of strings'));
  end if;
  for e, i in select a.value, a.ord - 1 from jsonb_array_elements(p_value) with ordinality as a(value, ord) loop
    errs := errs || public.pack_import_string_errors(e, format('%s[%s]', p_path, i), true);
  end loop;
  return errs;
end;
$$;

-- Errors of the keys of an object that are not in p_allowed.
create function pack_import_key_errors(p_object jsonb, p_prefix text, p_allowed text[]) returns jsonb
language sql
immutable
security invoker
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('path', p_prefix || k, 'message', 'is not a known key')
                            order by k), '[]'::jsonb)
  from jsonb_object_keys(p_object) as k
  where k <> all (p_allowed);
$$;

-- Errors of one meaning, source or translated: {definition, examples?}.
create function pack_import_meaning_errors(p_meaning jsonb, p_path text) returns jsonb
language plpgsql
immutable
security invoker
set search_path = ''
as $$
begin
  if jsonb_typeof(p_meaning) <> 'object' then
    return jsonb_build_array(jsonb_build_object('path', p_path, 'message', 'must be an object'));
  end if;
  return public.pack_import_key_errors(p_meaning, p_path || '.', '{definition, examples}')
      || public.pack_import_string_errors(p_meaning -> 'definition', p_path || '.definition', true)
      || public.pack_import_list_errors(p_meaning -> 'examples', p_path || '.examples');
end;
$$;

-- Errors of one item of the file, at path p_path (items[i]). Duplicate texts
-- are checked by pack_import, which sees the whole file.
create function pack_import_item_errors(p_item jsonb, p_path text) returns jsonb
language plpgsql
immutable
security invoker
set search_path = ''
as $$
declare
  errs        jsonb := '[]';
  kind        jsonb := p_item -> 'kind';
  is_word     boolean;
  meanings    jsonb := p_item -> 'meanings';
  tr          jsonb := p_item -> 'translation';
  tr_meanings jsonb;
  m           jsonb;
  i           bigint;
begin
  if jsonb_typeof(p_item) <> 'object' then
    return jsonb_build_array(jsonb_build_object('path', p_path, 'message', 'must be an object'));
  end if;

  errs := errs || public.pack_import_key_errors(p_item, p_path || '.',
    '{text, kind, ipa, pos, audio_url, context, synonyms, antonyms, meanings, translation}');

  errs := errs || public.pack_import_string_errors(p_item -> 'text', p_path || '.text', true, true, 200);

  if kind is null or jsonb_typeof(kind) = 'null' then
    errs := errs || jsonb_build_object('path', p_path || '.kind', 'message', 'is required');
  elsif jsonb_typeof(kind) <> 'string'
        or kind #>> '{}' not in ('word', 'phrase', 'idiom', 'collocation') then
    errs := errs || jsonb_build_object('path', p_path || '.kind',
                                       'message', 'must be word, phrase, idiom or collocation');
  end if;
  is_word := coalesce(kind = '"word"', false);

  -- Only a word must have ipa and pos; any item that gives them gives text.
  errs := errs || public.pack_import_string_errors(p_item -> 'ipa', p_path || '.ipa', is_word);
  errs := errs || public.pack_import_string_errors(p_item -> 'pos', p_path || '.pos', is_word);

  errs := errs || public.pack_import_string_errors(p_item -> 'audio_url', p_path || '.audio_url', false);
  if jsonb_typeof(p_item -> 'audio_url') = 'string' and p_item ->> 'audio_url' not like 'https://%' then
    errs := errs || jsonb_build_object('path', p_path || '.audio_url', 'message', 'must start with https://');
  end if;

  errs := errs || public.pack_import_string_errors(p_item -> 'context', p_path || '.context', false,
                                                   p_blank_ok => true);
  errs := errs || public.pack_import_list_errors(p_item -> 'synonyms', p_path || '.synonyms');
  errs := errs || public.pack_import_list_errors(p_item -> 'antonyms', p_path || '.antonyms');

  if meanings is null or jsonb_typeof(meanings) <> 'array' then
    errs := errs || jsonb_build_object('path', p_path || '.meanings', 'message', 'must be a list of meanings');
    meanings := null;
  elsif jsonb_array_length(meanings) = 0 then
    errs := errs || jsonb_build_object('path', p_path || '.meanings', 'message', 'must have at least one meaning');
  else
    for m, i in select a.value, a.ord - 1 from jsonb_array_elements(meanings) with ordinality as a(value, ord) loop
      errs := errs || public.pack_import_meaning_errors(m, format('%s.meanings[%s]', p_path, i));
    end loop;
  end if;

  if tr is null or jsonb_typeof(tr) = 'null' then
    return errs || jsonb_build_object('path', p_path || '.translation', 'message', 'is required');
  end if;
  if jsonb_typeof(tr) <> 'object' then
    return errs || jsonb_build_object('path', p_path || '.translation', 'message', 'must be an object');
  end if;

  errs := errs || public.pack_import_key_errors(tr, p_path || '.translation.', '{gloss, meanings}');
  errs := errs || public.pack_import_string_errors(tr -> 'gloss', p_path || '.translation.gloss', true, true);

  tr_meanings := tr -> 'meanings';
  if tr_meanings is null or jsonb_typeof(tr_meanings) <> 'array' then
    return errs || jsonb_build_object('path', p_path || '.translation.meanings',
                                      'message', 'must be a list of meanings');
  end if;
  for m, i in select a.value, a.ord - 1 from jsonb_array_elements(tr_meanings) with ordinality as a(value, ord) loop
    errs := errs || public.pack_import_meaning_errors(m, format('%s.translation.meanings[%s]', p_path, i));
  end loop;

  -- The counts only make sense once both lists are well formed.
  if meanings is not null and jsonb_array_length(meanings) > 0 then
    if jsonb_array_length(tr_meanings) <> jsonb_array_length(meanings) then
      errs := errs || jsonb_build_object('path', p_path || '.translation.meanings',
        'message', format('must have %s meanings, one per source meaning', jsonb_array_length(meanings)));
    else
      for i in 0 .. jsonb_array_length(meanings) - 1 loop
        if jsonb_typeof(meanings -> i::integer) = 'object'
           and jsonb_typeof(tr_meanings -> i::integer) = 'object'
           and jsonb_typeof(coalesce(meanings -> i::integer -> 'examples', '[]')) = 'array'
           and jsonb_typeof(coalesce(tr_meanings -> i::integer -> 'examples', '[]')) = 'array'
           and jsonb_array_length(coalesce(meanings -> i::integer -> 'examples', '[]'))
               <> jsonb_array_length(coalesce(tr_meanings -> i::integer -> 'examples', '[]')) then
          errs := errs || jsonb_build_object(
            'path', format('%s.translation.meanings[%s].examples', p_path, i),
            'message', format('must have %s examples, like its source meaning',
                              jsonb_array_length(coalesce(meanings -> i::integer -> 'examples', '[]'))));
        end if;
      end loop;
    end if;
  end if;

  return errs;
end;
$$;

-- Meanings in the stored shape: [{definition, examples}], examples always a list.
create function pack_import_meanings(p_meanings jsonb) returns jsonb
language sql
immutable
security invoker
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'definition', m.value -> 'definition',
           'examples', coalesce(m.value -> 'examples', '[]'::jsonb))
         order by m.ord), '[]'::jsonb)
  from jsonb_array_elements(p_meanings) with ordinality as m(value, ord);
$$;

-- The stored entry of a valid item: the vocab body without translations, in
-- the shape the envelope writes. kind is left out for a word, ipa and pos are
-- left out when absent, and audio_url and context are always present, null
-- when absent or blank, so a body the envelope stored before kinds existed and
-- the same item imported again compare equal.
create function pack_import_entry(p_item jsonb) returns jsonb
language sql
immutable
security invoker
set search_path = ''
as $$
  select jsonb_build_object(
           'word', btrim(p_item ->> 'text'),
           'audio_url', case when coalesce(p_item ->> 'audio_url', '') ~ '\S' then p_item -> 'audio_url' end,
           'context', case when coalesce(p_item ->> 'context', '') ~ '\S' then p_item -> 'context' end,
           'meanings', public.pack_import_meanings(p_item -> 'meanings'),
           'synonyms', coalesce(p_item -> 'synonyms', '[]'::jsonb),
           'antonyms', coalesce(p_item -> 'antonyms', '[]'::jsonb))
      || case when p_item ->> 'kind' = 'word' then '{}'::jsonb
              else jsonb_build_object('kind', p_item -> 'kind') end
      || coalesce((select jsonb_object_agg(k, p_item -> k)
                   from unnest(array['ipa', 'pos']) as k
                   where coalesce(p_item ->> k, '') ~ '\S'), '{}'::jsonb);
$$;

-- Import ----------------------------------------------------------------------

-- Imports one file (docs/pack-import-format.md) into the pack p_slug, all or
-- nothing. Returns either
--   {"errors": [{"path", "message"}, ...], "more": n}   nothing was written;
--       at most 200 errors, "more" counts the rest and is left out when zero
-- or
--   {"added", "updated", "unchanged", "other_langs_reset", "dry_run"}
-- An item is keyed by lower(btrim(text)). It is added when the pack lacks the
-- key, updated when its entry or its translation into target_lang differs from
-- the stored one, and unchanged otherwise; items of the pack absent from the
-- file are left alone. When an entry changes, the pack_words trigger sends the
-- translations of that item back to pending; other_langs_reset counts those of
-- languages other than target_lang that were not pending yet. A dry run
-- validates and counts, and writes nothing.
create function pack_import(p_slug text, p_file jsonb, p_dry_run boolean) returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  errs         jsonb := '[]';
  pack         public.language_packs%rowtype;
  items        jsonb;
  n_items      integer;
  target       text;
  origin_text  text;
  item         jsonb;
  i            integer;
  n_added      bigint;
  n_updated    bigint;
  n_unchanged  bigint;
  n_reset      bigint;
begin
  if p_file is null or jsonb_typeof(p_file) <> 'object' then
    return jsonb_build_object('errors', jsonb_build_array(
      jsonb_build_object('path', '', 'message', 'the file must be a JSON object')));
  end if;

  select * into pack from public.language_packs as p where p.slug = p_slug;

  -- Header --------------------------------------------------------------------
  errs := errs || public.pack_import_key_errors(p_file, '',
    '{$schema, format, pack, source_lang, target_lang, origin, items}');
  if p_file ? '$schema' and jsonb_typeof(p_file -> '$schema') <> 'string' then
    errs := errs || jsonb_build_object('path', '$schema', 'message', 'must be a string');
  end if;

  if p_file -> 'format' is distinct from '"os-widget/pack-import@1"' then
    errs := errs || jsonb_build_object('path', 'format', 'message', 'must be os-widget/pack-import@1');
  end if;

  if jsonb_typeof(p_file -> 'pack') is distinct from 'string' then
    errs := errs || jsonb_build_object('path', 'pack', 'message', 'is required and must be a string');
  elsif pack.id is null then
    errs := errs || jsonb_build_object('path', 'pack', 'message', format('no pack has the slug %s', p_slug));
  elsif p_file ->> 'pack' <> p_slug then
    errs := errs || jsonb_build_object('path', 'pack',
                                       'message', format('must be %s, the pack being imported into', p_slug));
  end if;

  if jsonb_typeof(p_file -> 'source_lang') is distinct from 'string'
     or p_file ->> 'source_lang' !~ '^[a-z]{2,3}$' then
    errs := errs || jsonb_build_object('path', 'source_lang',
                                       'message', 'must be a 2 or 3 letter lower-case language code');
  elsif pack.id is not null and p_file ->> 'source_lang' <> pack.source_lang then
    errs := errs || jsonb_build_object('path', 'source_lang',
      'message', format('must be %s, the source language of the pack', pack.source_lang));
  end if;

  if jsonb_typeof(p_file -> 'target_lang') is distinct from 'string'
     or p_file ->> 'target_lang' !~ '^[a-z]{2,3}$' then
    errs := errs || jsonb_build_object('path', 'target_lang',
                                       'message', 'must be a 2 or 3 letter lower-case language code');
  elsif pack.id is not null and p_file ->> 'target_lang' <> all (pack.target_langs) then
    errs := errs || jsonb_build_object('path', 'target_lang',
      'message', format('must be one of the target languages of the pack: %s',
                        coalesce(nullif(array_to_string(pack.target_langs, ', '), ''), 'none yet')));
  end if;

  errs := errs || public.pack_import_string_errors(p_file -> 'origin', 'origin', true, false, 200);

  -- Items ---------------------------------------------------------------------
  items := p_file -> 'items';
  if items is null or jsonb_typeof(items) <> 'array' then
    errs := errs || jsonb_build_object('path', 'items', 'message', 'must be a list of items');
  elsif jsonb_array_length(items) not between 1 and 2000 then
    -- Too many items are not checked one by one: the file is rejected anyway.
    errs := errs || jsonb_build_object('path', 'items', 'message', 'must have between 1 and 2000 items');
  else
    n_items := jsonb_array_length(items);
    for i in 0 .. n_items - 1 loop
      errs := errs || public.pack_import_item_errors(items -> i, format('items[%s]', i));
    end loop;

    -- A text that repeats an earlier one (same lower(btrim(text))) is an error
    -- on the later item.
    errs := errs || coalesce((
      select jsonb_agg(jsonb_build_object(
               'path', format('items[%s].text', d.idx),
               'message', format('repeats the text of items[%s]', d.first_idx))
             order by d.idx)
      from (
        select t.idx, min(t.idx) over (partition by t.key) as first_idx
        from (
          select (a.ord - 1)::integer as idx, lower(btrim(a.value ->> 'text')) as key
          from jsonb_array_elements(items) with ordinality as a(value, ord)
          where jsonb_typeof(a.value -> 'text') = 'string'
            and a.value ->> 'text' ~ '\S'
        ) as t
      ) as d
      where d.idx <> d.first_idx), '[]'::jsonb);
  end if;

  if jsonb_array_length(errs) > 0 then
    -- Header errors first, then each item's, then repeated texts.
    return jsonb_build_object('errors', (
             select jsonb_agg(e.value order by e.ord)
             from jsonb_array_elements(errs) with ordinality as e(value, ord)
             where e.ord <= 200))
        || case when jsonb_array_length(errs) > 200
                then jsonb_build_object('more', jsonb_array_length(errs) - 200)
                else '{}'::jsonb end;
  end if;

  -- Classify --------------------------------------------------------------------
  target := p_file ->> 'target_lang';
  origin_text := p_file ->> 'origin';

  -- Concurrent imports into one pack run one after the other, so each one
  -- classifies against what the previous one wrote.
  if not p_dry_run then
    perform pg_advisory_xact_lock(hashtext('os-widget.pack_import:' || p_slug));
  end if;

  create temp table if not exists pack_import_rows (
    word          text primary key,
    entry         jsonb not null,
    gloss         text not null,
    meanings      jsonb not null,
    state         text not null,     -- added, updated or unchanged
    write_word    boolean not null,  -- pack_words needs the entry, origin and done status
    entry_changed boolean not null   -- a stored entry differs, so the trigger resets translations
  ) on commit drop;
  truncate pack_import_rows;

  insert into pack_import_rows (word, entry, gloss, meanings, state, write_word, entry_changed)
  select n.word, n.entry, n.gloss, n.meanings,
         case when w.word is null then 'added'
              when w.entry is distinct from n.entry or w.enrich_status <> 'done'
                or t.word is null or t.status <> 'done' or t.provider is not null
                or t.gloss is distinct from n.gloss or t.meanings is distinct from n.meanings
                then 'updated'
              else 'unchanged' end,
         w.word is null or w.entry is distinct from n.entry or w.enrich_status <> 'done',
         w.word is not null and w.entry is distinct from n.entry
  from (
    select lower(btrim(a.value ->> 'text')) as word,
           public.pack_import_entry(a.value) as entry,
           a.value #>> '{translation,gloss}' as gloss,
           public.pack_import_meanings(a.value #> '{translation,meanings}') as meanings
    from jsonb_array_elements(items) as a(value)
  ) as n
  left join public.pack_words as w on w.pack_id = pack.id and w.word = n.word
  left join public.pack_word_translations as t
    on t.pack_id = pack.id and t.word = n.word and t.lang = target;

  select count(*) filter (where r.state = 'added'),
         count(*) filter (where r.state = 'updated'),
         count(*) filter (where r.state = 'unchanged')
  into n_added, n_updated, n_unchanged
  from pack_import_rows as r;

  select count(*) into n_reset
  from pack_import_rows as r
  join public.pack_word_translations as t on t.pack_id = pack.id and t.word = r.word
  where r.entry_changed
    and t.lang <> target
    and t.status <> 'pending';

  -- Write -----------------------------------------------------------------------
  if not p_dry_run then
    -- The entry is written first: its trigger resets every translation of a
    -- changed item, and the target_lang row is then written below.
    insert into public.pack_words as w (pack_id, word, entry, origin, enrich_status)
    select pack.id, r.word, r.entry, origin_text, 'done'
    from pack_import_rows as r
    where r.write_word
    on conflict (pack_id, word) do update
      set entry = excluded.entry,
          origin = excluded.origin,
          enrich_status = 'done',
          enrich_error = null,
          updated_at = now();

    insert into public.pack_word_translations as t
      (pack_id, word, lang, status, gloss, meanings, provider, error, reviewed_fields, updated_at)
    select pack.id, r.word, target, 'done', r.gloss, r.meanings, null, null, '{}', now()
    from pack_import_rows as r
    where r.state <> 'unchanged'
    on conflict (pack_id, word, lang) do update
      set status = 'done',
          gloss = excluded.gloss,
          meanings = excluded.meanings,
          provider = null,
          error = null,
          reviewed_fields = '{}',
          updated_at = now();
  end if;

  drop table pack_import_rows;

  return jsonb_build_object(
    'added', n_added,
    'updated', n_updated,
    'unchanged', n_unchanged,
    'other_langs_reset', n_reset,
    'dry_run', p_dry_run
  );
end;
$$;

-- vocab_tick: label an item without a part of speech by its kind ---------------
--
-- Same function as in 20261203000000_language_packs.sql except the summary: an
-- idiom, phrase or collocation may have no pos, and '(' || null || ...) made
-- the whole summary null. A body without pos has a kind (a word always has pos).
create or replace function vocab_tick() returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  warnings      text[] := '{}';
  cfg           jsonb;
  v             jsonb;
  enabled       boolean := true;
  interval_min  integer := 60;
  when_done     text := 'rotate';
  prio          text := 'normal';
  ttl_s         integer := 86400;
  last_sent     timestamptz;
  picked_pack   uuid;
  picked_word   text;
  last_pack     uuid;
  last_word     text;
  word_count    bigint;
  rotated       boolean := false;
  body          jsonb;
  new_id        text;
  first_def     text;
begin
  -- Overlapping runs wait for each other instead of sending twice.
  perform pg_advisory_xact_lock(hashtext('os-widget.vocab_tick'));

  select coalesce(jsonb_object_agg(s.key, s.value), '{}')
  into cfg
  from public.settings as s
  where s.key like 'vocab\_%';

  -- A missing key silently uses its default; a present but invalid one warns.
  v := cfg -> 'vocab_enabled';
  if v is not null then
    if jsonb_typeof(v) = 'boolean' then
      enabled := v::boolean;
    else
      warnings := array_append(warnings, 'vocab_enabled');
    end if;
  end if;

  v := cfg -> 'vocab_interval_minutes';
  if v is not null then
    -- CASE guarantees the cast only runs on a JSON number.
    if (case when jsonb_typeof(v) = 'number'
            then v::numeric = trunc(v::numeric) and v::numeric between 1 and 5256000  -- at most ten years
            else false end) then
      interval_min := v::integer;
    else
      warnings := array_append(warnings, 'vocab_interval_minutes');
    end if;
  end if;

  v := cfg -> 'vocab_when_exhausted';
  if v is not null then
    if jsonb_typeof(v) = 'string' and v #>> '{}' in ('stop', 'rotate') then
      when_done := v #>> '{}';
    else
      warnings := array_append(warnings, 'vocab_when_exhausted');
    end if;
  end if;

  v := cfg -> 'vocab_priority';
  if v is not null then
    if jsonb_typeof(v) = 'string' and v #>> '{}' in ('low', 'normal', 'high') then
      prio := v #>> '{}';
    else
      warnings := array_append(warnings, 'vocab_priority');
    end if;
  end if;

  v := cfg -> 'vocab_item_ttl_seconds';
  if v is not null then
    if (case when jsonb_typeof(v) = 'number'
            then v::numeric = trunc(v::numeric) and v::numeric between 1 and 31536000  -- at most one year
            else false end) then
      ttl_s := v::integer;
    else
      warnings := array_append(warnings, 'vocab_item_ttl_seconds');
    end if;
  end if;

  v := cfg -> 'vocab_last_sent_at';
  if v is not null and jsonb_typeof(v) <> 'null' then
    begin
      if jsonb_typeof(v) <> 'string' then
        raise exception using errcode = '22007';
      end if;
      last_sent := (v #>> '{}')::timestamptz;
    exception when others then
      -- Treated as never sent, so the next run sends and rewrites it.
      last_sent := null;
      warnings := array_append(warnings, 'vocab_last_sent_at');
    end;
  end if;

  if not enabled then
    return jsonb_build_object('status', 'disabled', 'warnings', to_jsonb(warnings));
  end if;

  -- One minute of slack absorbs the jitter between cron runs, so a run that
  -- fires slightly early does not push the send a whole cron period later.
  if last_sent is not null
     and now() < last_sent + make_interval(mins => interval_min) - interval '1 minute' then
    return jsonb_build_object('status', 'not_due', 'warnings', to_jsonb(warnings));
  end if;

  -- Plain for update, not skip locked: the advisory lock already serializes
  -- runs, and skipping a row an ingest briefly locks would look like
  -- "every word was sent" and trigger a rotation by mistake.
  select w.pack_id, w.word into picked_pack, picked_word
  from public.pack_words as w
  join public.language_packs as p on p.id = w.pack_id
  where p.status = 'published'
    and w.enrich_status = 'done'
    and w.sent_at is null
  order by random()
  limit 1
  for update of w;

  if not found then
    select count(*) into word_count
    from public.pack_words as w
    join public.language_packs as p on p.id = w.pack_id
    where p.status = 'published'
      and w.enrich_status = 'done';
    if word_count = 0 then
      return jsonb_build_object('status', 'empty', 'warnings', to_jsonb(warnings));
    end if;
    if when_done = 'stop' then
      return jsonb_build_object('status', 'exhausted', 'warnings', to_jsonb(warnings));
    end if;

    -- Rotate: start over, but never resend the word that was just sent. With
    -- several published packs a word is the pair (pack, word).
    select w.pack_id, w.word into last_pack, last_word
    from public.pack_words as w
    join public.language_packs as p on p.id = w.pack_id
    where p.status = 'published'
      and w.enrich_status = 'done'
    order by w.sent_at desc nulls last, w.pack_id, w.word
    limit 1;

    update public.pack_words as w
    set sent_at = null
    from public.language_packs as p
    where p.id = w.pack_id
      and p.status = 'published'
      and w.sent_at is not null;
    rotated := true;

    select w.pack_id, w.word into picked_pack, picked_word
    from public.pack_words as w
    join public.language_packs as p on p.id = w.pack_id
    where p.status = 'published'
      and w.enrich_status = 'done'
      and w.sent_at is null
      and (word_count = 1 or (w.pack_id, w.word) <> (last_pack, last_word))
    order by random()
    limit 1
    for update of w;

  end if;

  body := public.pack_word_body(picked_pack, picked_word);
  first_def := body #>> '{meanings,0,definition}';

  insert into public.items (id, kind, source, priority, title, summary, body, dedupe_key, expires_at)
  values (
    gen_random_uuid()::text,
    'vocab',
    'vocab-cron',
    prio,
    body ->> 'word',
    '(' || coalesce(body ->> 'pos', body ->> 'kind') || ') ' || left(first_def, 140),
    body,
    'vocab:' || picked_word || ':' || to_char(now() at time zone 'UTC', 'YYYYMMDD"T"HH24MI'),
    now() + make_interval(secs => ttl_s)
  )
  on conflict (dedupe_key) do nothing
  returning id into new_id;

  if new_id is null then
    return jsonb_build_object('status', 'duplicate', 'word', picked_word,
                              'warnings', to_jsonb(warnings));
  end if;

  update public.pack_words as w
  set sent_at = now()
  where w.pack_id = picked_pack
    and w.word = picked_word;

  insert into public.settings (key, value)
  values ('vocab_last_sent_at', to_jsonb(now()))
  on conflict (key) do update set value = excluded.value;

  return jsonb_build_object(
    'status', 'sent',
    'word', picked_word,
    'item_id', new_id,
    'rotated', rotated,
    'warnings', to_jsonb(warnings)
  );
end;
$$;

-- Privileges ------------------------------------------------------------------

-- Postgres grants execute to public by default, and PostgREST would expose the
-- functions to the anon key. Only the Worker's service role may call them; the
-- helpers need the grant too, because pack_import runs them as its caller.
-- vocab_tick keeps the grants it had (create or replace does not change them).
revoke execute on function public.pack_info(text) from public, anon, authenticated;
revoke execute on function public.pack_list() from public, anon, authenticated;
revoke execute on function public.pack_create(text, text, text, text[], jsonb) from public, anon, authenticated;
revoke execute on function public.pack_update(text, jsonb) from public, anon, authenticated;
revoke execute on function public.pack_import_string_errors(jsonb, text, boolean, boolean, integer, boolean) from public, anon, authenticated;
revoke execute on function public.pack_import_list_errors(jsonb, text) from public, anon, authenticated;
revoke execute on function public.pack_import_key_errors(jsonb, text, text[]) from public, anon, authenticated;
revoke execute on function public.pack_import_meaning_errors(jsonb, text) from public, anon, authenticated;
revoke execute on function public.pack_import_item_errors(jsonb, text) from public, anon, authenticated;
revoke execute on function public.pack_import_meanings(jsonb) from public, anon, authenticated;
revoke execute on function public.pack_import_entry(jsonb) from public, anon, authenticated;
revoke execute on function public.pack_import(text, jsonb, boolean) from public, anon, authenticated;
grant execute on function public.pack_info(text) to service_role;
grant execute on function public.pack_list() to service_role;
grant execute on function public.pack_create(text, text, text, text[], jsonb) to service_role;
grant execute on function public.pack_update(text, jsonb) to service_role;
grant execute on function public.pack_import_string_errors(jsonb, text, boolean, boolean, integer, boolean) to service_role;
grant execute on function public.pack_import_list_errors(jsonb, text) to service_role;
grant execute on function public.pack_import_key_errors(jsonb, text, text[]) to service_role;
grant execute on function public.pack_import_meaning_errors(jsonb, text) to service_role;
grant execute on function public.pack_import_item_errors(jsonb, text) to service_role;
grant execute on function public.pack_import_meanings(jsonb) to service_role;
grant execute on function public.pack_import_entry(jsonb) to service_role;
grant execute on function public.pack_import(text, jsonb, boolean) to service_role;

-- Import is now the only writer of pack items.
drop function public.vocab_upsert(text, jsonb);
