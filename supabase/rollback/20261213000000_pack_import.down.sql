-- Undoes supabase/migrations/20261213000000_pack_import.sql without a full
-- restore. Not applied by `supabase db push`: run it by hand, in one
-- transaction, against the database to roll back:
--
--   psql "$SUPABASE_DB_URL" -v ON_ERROR_STOP=1 -1 -f supabase/rollback/20261213000000_pack_import.down.sql
--
-- It drops the pack management and import functions, restores vocab_upsert and
-- vocab_tick exactly as 20261203000000_language_packs.sql defined them, with
-- the same grants, and removes the migration from the history so a later
-- `db push` applies it again.
--
-- No data is lost: packs, items and translations written by an import stay.
-- After the rollback, vocab_tick again gives a null summary to an item without
-- pos, so an imported idiom without pos makes its send fail until the
-- migration is applied again.

drop function public.pack_import(text, jsonb, boolean);
drop function public.pack_import_entry(jsonb);
drop function public.pack_import_meanings(jsonb);
drop function public.pack_import_item_errors(jsonb, text);
drop function public.pack_import_meaning_errors(jsonb, text);
drop function public.pack_import_key_errors(jsonb, text, text[]);
drop function public.pack_import_list_errors(jsonb, text);
drop function public.pack_import_string_errors(jsonb, text, boolean, boolean, integer, boolean);
drop function public.pack_update(text, jsonb);
drop function public.pack_create(text, text, text, text[], jsonb);
drop function public.pack_list();
drop function public.pack_info(text);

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

-- Same grants as 20261203000000_language_packs.sql.
revoke execute on function public.vocab_upsert(text, jsonb) from public, anon, authenticated;
revoke execute on function public.vocab_tick() from public, anon, authenticated;
grant execute on function public.vocab_upsert(text, jsonb) to service_role;
grant execute on function public.vocab_tick() to service_role;

delete from supabase_migrations.schema_migrations where version = '20261213000000';
