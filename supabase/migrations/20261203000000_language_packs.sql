-- Language packs: words grouped into packs, plus one translation row per word
-- and language. Replaces the global vocab_words table. See docs/architecture.md
-- section 4.4 for which component writes and reads each column.
--
-- The existing words move into a published pack "English" with Vietnamese as
-- its target language, and vocab_upsert / vocab_tick keep their signatures and
-- behaviour, so the Worker and the CLI do not change.
--
-- Rollback without a full restore: supabase/rollback/20261203000000_language_packs.down.sql.

create table language_packs (
  id            uuid primary key default gen_random_uuid(),
  slug          text not null unique check (slug ~ '^[a-z0-9][a-z0-9-]{0,62}$'),
  name          text not null check (btrim(name) <> ''),
  source_lang   text not null check (source_lang ~ '^[a-z]{2,3}$'),
  -- Languages a pack is translated into. Every element is a 2 or 3 letter code
  -- and none is null (array_to_string skips nulls, so they are checked apart).
  target_langs  text[] not null default '{}'
                check (array_position(target_langs, null) is null
                       and array_to_string(target_langs, ',') ~ '^([a-z]{2,3}(,[a-z]{2,3})*)?$'),
  status        text not null default 'draft' check (status in ('draft', 'published')),
  sources       jsonb not null default '[]'      -- [{"name", "url", "license"}], shown on the pack page
                check (jsonb_typeof(sources) = 'array'),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

create table pack_words (
  pack_id        uuid not null references language_packs (id) on delete cascade,
  word           text not null check (word = lower(btrim(word)) and word <> ''),
  entry          jsonb,                           -- vocab body without translations; null until enriched
  origin         text not null,                   -- book title or dictionary API name
  enrich_status  text not null default 'pending' check (enrich_status in ('pending', 'done', 'failed')),
  enrich_error   text,
  added_at       timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  sent_at        timestamptz,                     -- global sender only; the web-app plan drops it
  primary key (pack_id, word),
  check (enrich_status <> 'done' or entry is not null)
);

-- The pipeline looks for words to enrich per pack; vocab_tick looks for unsent words.
create index pack_words_pack_status on pack_words (pack_id, enrich_status);
create index pack_words_sent_at on pack_words (sent_at);

create table pack_word_translations (
  pack_id          uuid not null,
  word             text not null,
  lang             text not null check (lang ~ '^[a-z]{2,3}$'),
  status           text not null default 'pending' check (status in ('pending', 'done', 'failed')),
  gloss            text,                          -- short meaning in context
  meanings         jsonb,                         -- [{"definition", "examples": [..]}], same shape and length as entry.meanings
  provider         text,                          -- which translation service produced it
  error            text,
  -- Field paths an admin edited, never overwritten by a re-run. A path is
  -- "gloss", "meanings[N].definition" or "meanings[N].examples[M]", counted
  -- from 0, the same names the envelope crate uses in its errors.
  reviewed_fields  text[] not null default '{}',
  updated_at       timestamptz not null default now(),
  primary key (pack_id, word, lang),
  foreign key (pack_id, word) references pack_words (pack_id, word) on delete cascade,
  check (status <> 'done' or (gloss is not null and meanings is not null))
);

-- Two rules of the data contract hold for every writer of pack_words, not
-- only vocab_upsert: entry never stores a translations key, and when a stored
-- entry actually changes, that word's translations no longer match their
-- source, so they go back to pending and reviewed_fields loses every path that
-- no longer exists in the new entry.
create function pack_words_strip_translations() returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  new.entry := new.entry - 'translations';
  return new;
end;
$$;

create trigger pack_words_strip_translations
  before insert or update of entry on pack_words
  for each row execute function pack_words_strip_translations();

create function pack_words_reset_translations() returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  update public.pack_word_translations as t
  set status = 'pending',
      error = null,
      updated_at = now(),
      reviewed_fields = array(
        select f
        from unnest(t.reviewed_fields) with ordinality as rf(f, ord)
        where f = 'gloss'
           or (f ~ '^meanings\[\d+\]\.(definition|examples\[\d+\])$'
               and new.entry #> string_to_array(
                     regexp_replace(f, '\[(\d+)\]', '.\1', 'g'), '.') is not null)
        order by rf.ord
      )
  where t.pack_id = new.pack_id
    and t.word = new.word;
  return null;
end;
$$;

create trigger pack_words_reset_translations
  after update of entry on pack_words
  for each row
  when (old.entry is distinct from new.entry)
  execute function pack_words_reset_translations();

-- Same two layers as the other tables: no table privileges for client roles,
-- and RLS on with no policies. Only the service role (the Worker) reaches them.
revoke all on language_packs from anon, authenticated;
revoke all on pack_words from anon, authenticated;
revoke all on pack_word_translations from anon, authenticated;
alter table language_packs enable row level security;
alter table pack_words enable row level security;
alter table pack_word_translations enable row level security;

-- The pack every word stored so far belongs to.
insert into language_packs (slug, name, source_lang, target_langs, status, sources)
values (
  'english', 'English', 'en', '{vi}', 'published',
  '[{"name": "Free Dictionary API (Wiktionary)", "url": "https://dictionaryapi.dev",
     "license": "CC BY-SA 3.0 (API response); Wiktionary text CC BY-SA 4.0"}]'
);

-- Move the words. A copy that loses a row or a context aborts the migration,
-- and with it the drop of vocab_words below.
do $$
declare
  english       uuid := (select id from public.language_packs where slug = 'english');
  old_words     bigint;
  new_words     bigint;
  old_contexts  bigint;
  new_contexts  bigint;
begin
  -- No ingest or cron run may write a word between this copy and the drop of
  -- vocab_words below: such a write would be lost. The lock lasts until the
  -- migration commits. Reads still go on; a writer waits, then fails once
  -- vocab_words is gone, and the next cron run or a repeated ingest uses the
  -- new functions.
  lock table public.vocab_words in exclusive mode;

  insert into public.pack_words (pack_id, word, entry, origin, enrich_status, added_at, updated_at, sent_at)
  select english, v.word, v.entry - 'translations', v.origin, 'done', v.added_at, v.added_at, v.sent_at
  from public.vocab_words as v;

  select count(*), count(*) filter (where coalesce(btrim(v.entry ->> 'context'), '') <> '')
  into old_words, old_contexts
  from public.vocab_words as v;

  select count(*), count(*) filter (where coalesce(btrim(w.entry ->> 'context'), '') <> '')
  into new_words, new_contexts
  from public.pack_words as w
  where w.pack_id = english;

  if old_words <> new_words or old_contexts <> new_contexts then
    raise exception 'copy mismatch: % words and % contexts in vocab_words, % and % in pack_words',
      old_words, old_contexts, new_words, new_contexts;
  end if;
end;
$$;

drop table vocab_words;

-- The body of a vocab item for one pack word: the stored entry (a translations
-- key that reached it anyway is removed, so a caller-supplied map never reaches
-- clients) plus "translations": {"<lang>": {"gloss", "meanings", "provider"}}
-- built from the done rows whose language is one of the pack's target_langs.
-- Without such a row the key is absent, so the body equals the stored entry.
-- Returns null for an unknown word or a word without entry. It does not look at
-- enrich_status: the sender only asks for done words.
create function pack_word_body(p_pack_id uuid, p_word text) returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select (w.entry - 'translations') || coalesce(
    (select jsonb_build_object('translations', jsonb_object_agg(
              t.lang,
              jsonb_build_object('gloss', t.gloss, 'meanings', t.meanings)
                || case when t.provider is null then '{}'::jsonb
                        else jsonb_build_object('provider', t.provider) end))
     from public.pack_word_translations as t
     where t.pack_id = w.pack_id
       and t.word = w.word
       and t.status = 'done'
       and t.lang = any (p.target_langs)
     having count(*) > 0),
    '{}'::jsonb)
  from public.pack_words as w
  join public.language_packs as p on p.id = w.pack_id
  where w.pack_id = p_pack_id
    and w.word = p_word;
$$;

-- Progress of one pack, for the admin page and the pipeline's status call:
--   {"words": {"pending": n, "done": n, "failed": n, "total": n},
--    "translations": {"<lang>": {"pending": n, "done": n, "failed": n}}}
-- Every status is present, zero included. translations lists the pack's
-- target_langs plus any other language that has rows. Null for an unknown pack.
create function pack_counts(p_pack_id uuid) returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select jsonb_build_object(
    'words', (
      select jsonb_object_agg(s.status, (select count(*) from public.pack_words as w
                                         where w.pack_id = p.id and w.enrich_status = s.status))
             || jsonb_build_object('total', (select count(*) from public.pack_words as w
                                              where w.pack_id = p.id))
      from unnest(array['pending', 'done', 'failed']) as s(status)
    ),
    'translations', (
      select coalesce(jsonb_object_agg(l.lang, (
               select jsonb_object_agg(s.status, (select count(*) from public.pack_word_translations as t
                                                  where t.pack_id = p.id and t.lang = l.lang
                                                    and t.status = s.status))
               from unnest(array['pending', 'done', 'failed']) as s(status))), '{}'::jsonb)
      from (select unnest(p.target_langs) as lang
            union
            select t.lang from public.pack_word_translations as t where t.pack_id = p.id) as l
    )
  )
  from public.language_packs as p
  where p.id = p_pack_id;
$$;

-- Stores a batch of vocab bodies the Worker already validated, in the English
-- pack. The key is the trimmed, lower-cased word, so ingesting a word again
-- never duplicates it. Ingesting again replaces entry and origin and keeps
-- added_at (and the send state), so a re-ingested word is not sent again early.
-- When the new entry has no context but the stored one has, the stored context
-- is kept: a dictionary ingest after a book ingest must not lose the sentence
-- from the book. Within one batch the last occurrence of a word wins. Returns
-- the number of distinct words written. The triggers on pack_words strip a
-- translations key and reset the translations of a changed entry.
--
-- The body never names sent_at: plpgsql resolves columns at run time, and the
-- web-app plan drops that column.
create or replace function vocab_upsert(p_origin text, p_words jsonb) returns integer
language plpgsql
security invoker
set search_path = ''
as $$
declare
  english  uuid;
  written  integer;
begin
  if p_words is null or jsonb_typeof(p_words) <> 'array' then
    raise exception 'p_words must be a JSON array' using errcode = '22023';
  end if;

  select p.id into english from public.language_packs as p where p.slug = 'english';
  if english is null then
    raise exception 'the english language pack is missing' using errcode = 'P0002';
  end if;

  insert into public.pack_words as v (pack_id, word, entry, origin, enrich_status)
  select distinct on (w.word) english, w.word, w.entry, p_origin, 'done'
  from (
    select lower(btrim(e.value ->> 'word')) as word, e.value as entry, e.ord
    from jsonb_array_elements(p_words) with ordinality as e(value, ord)
  ) as w
  order by w.word, w.ord desc
  on conflict (pack_id, word) do update
    set entry = case
                  when coalesce(btrim(excluded.entry ->> 'context'), '') = ''
                   and coalesce(btrim(v.entry ->> 'context'), '') <> ''
                  then excluded.entry || jsonb_build_object('context', v.entry -> 'context')
                  else excluded.entry
                end,
        origin = excluded.origin,
        enrich_status = 'done',
        enrich_error = null,
        updated_at = now();

  get diagnostics written = row_count;
  return written;
end;
$$;

-- One cron run, in one transaction. Returns a JSON object whose status is one of:
--   disabled   vocab_enabled is false
--   not_due    the interval since the last send has not elapsed
--   empty      no published pack has an enriched word
--   exhausted  every word was sent and vocab_when_exhausted is "stop"
--   duplicate  the item for this word and minute already exists (only possible
--              when a single-word store rotates twice within one minute)
--   sent       one item was created; also carries word, item_id and rotated
-- Every result carries warnings: the settings keys whose value had the wrong
-- type or range and were replaced by their default. A bad setting never makes
-- the function fail, and no item is ever created without a word.
--
-- Words come from published packs and must be enriched (enrich_status done);
-- the item body is pack_word_body, so done translations ride along.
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
    '(' || (body ->> 'pos') || ') ' || left(first_def, 140),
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

-- Postgres grants execute to public by default, and PostgREST would expose
-- the functions to the anon key. Only the Worker's service role may call them.
revoke execute on function public.pack_words_strip_translations() from public, anon, authenticated;
revoke execute on function public.pack_words_reset_translations() from public, anon, authenticated;
revoke execute on function public.pack_word_body(uuid, text) from public, anon, authenticated;
revoke execute on function public.pack_counts(uuid) from public, anon, authenticated;
revoke execute on function public.vocab_upsert(text, jsonb) from public, anon, authenticated;
revoke execute on function public.vocab_tick() from public, anon, authenticated;
grant execute on function public.pack_word_body(uuid, text) to service_role;
grant execute on function public.pack_counts(uuid) to service_role;
grant execute on function public.vocab_upsert(text, jsonb) to service_role;
grant execute on function public.vocab_tick() to service_role;
