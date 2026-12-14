-- Undoes supabase/migrations/20261214000000_multi_user.sql without a full
-- restore. Not applied by `supabase db push`: run it by hand, in one
-- transaction, against the database to roll back (after the contract
-- migration's down script, when that one was applied):
--
--   psql "$SUPABASE_DB_URL" -v ON_ERROR_STOP=1 -1 -f supabase/rollback/20261214000000_multi_user.down.sql
--
-- It puts the owner's send history back into pack_words.sent_at and the owner's
-- vocab settings back into settings, restores record_item_event,
-- purge_old_rows, pack_update and vocab_tick exactly as the earlier migrations
-- defined them, gives the anon key its read access to events and Realtime
-- back, drops every table, column, trigger and function the migration added,
-- and removes the migration from the history so a later `db push` applies it
-- again.
--
-- Lost on purpose: every account other than the owner, with its devices,
-- items, events, packs and word state (the old schema has no user, so their
-- items would reach the owner's Mac); known words; sessions and sign-in codes;
-- pack descriptions and prices. vocab_when_exhausted comes back as "rotate".

-- No writer may change these tables between the copies below and the drops.
lock table items, events, pack_words, settings, users, user_word_state in exclusive mode;

delete from events where user_id <> (select u.id from users as u where u.is_owner);
delete from items where user_id <> (select u.id from users as u where u.is_owner);

alter table pack_words add column sent_at timestamptz;
create index pack_words_sent_at on pack_words (sent_at);

update pack_words as w
set sent_at = s.last_sent_at
from user_word_state as s
join users as u on u.id = s.user_id and u.is_owner
where s.pack_id = w.pack_id
  and s.word = w.word
  and s.last_sent_at is not null;

insert into settings (key, value)
select k.key, k.value
from users as u
cross join lateral (values
  ('vocab_enabled',          to_jsonb(u.vocab_enabled)),
  ('vocab_interval_minutes', to_jsonb(u.interval_minutes)),
  ('vocab_when_exhausted',   '"rotate"'::jsonb),
  ('vocab_last_sent_at',     coalesce(to_jsonb(u.last_sent_at), 'null'::jsonb))
) as k(key, value)
where u.is_owner
on conflict (key) do update set value = excluded.value;

drop trigger events_signal on events;
drop function events_signal();

drop function vocab_tick_user(uuid, timestamptz);
drop function admin_users();
drop function item_mark_known(uuid, text);
drop function user_mark_known(uuid, uuid, text, boolean);
drop function user_words(uuid, text);
drop function user_set_pack(uuid, uuid, boolean);
drop function user_acquire_pack(uuid, uuid);
drop function store_pack(uuid, text);
drop function store_list(uuid);
drop function store_counts(uuid);
drop function user_update_settings(uuid, jsonb);
drop function web_session_end(text);
drop function web_session_user(text);
drop function web_session_start(uuid, text, timestamptz);
drop function login_code_issue(uuid, text, timestamptz);
drop function device_delete(text);
drop function device_user(text);
drop function owner_bind(text);
drop function account_register(text, text, text, text);
drop function login_code_check(text, text);

-- The functions below are copied verbatim from the earlier migrations; only
-- "create function" became "create or replace function", which keeps their
-- grants.

-- From 20261122000000_items_events.sql.
-- Writes one event per change in the same transaction as the item change,
-- so the event log never drifts from the data.
create or replace function record_item_event() returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    insert into public.events (type, item_id) values ('item.created', new.id);
    return new;
  end if;

  if old.read_at is null and new.read_at is not null then
    insert into public.events (type, item_id) values ('item.read', new.id);
  elsif old.read_at is not null and new.read_at is null then
    insert into public.events (type, item_id) values ('item.unread', new.id);
  end if;

  if old.deleted_at is null and new.deleted_at is not null then
    insert into public.events (type, item_id) values ('item.deleted', new.id);
  end if;

  return new;
end;
$$;

-- From 20261123000000_access_realtime_cleanup.sql.
-- Permanently removes rows nobody needs any more:
-- 1. Expired items. Clients already hide them by expires_at, so there is no
--    grace period and no event.
-- 2. Items soft-deleted more than 30 days ago. This matches the event
--    retention, so a client that catches up within 30 days still sees the
--    item.deleted event before the item disappears. Clients offline longer
--    rely on periodic reconciliation with GET /items.
-- 3. Events older than 30 days.
-- Retention is independent of an item's ttl, which defaults to 7 days.
-- security definer lets the cron job run it regardless of the caller's
-- privileges; the empty search_path stops a caller from shadowing the tables.
create or replace function purge_old_rows() returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.items
  where expires_at < now()
     or deleted_at < now() - interval '30 days';

  delete from public.events
  where created_at < now() - interval '30 days';
end;
$$;

-- From 20261213000000_pack_import.sql.
-- Changes the keys of p_patch, which may only be name, target_langs, status and
-- sources, and returns the pack as pack_info does. An unknown key or a value of
-- the wrong JSON type raises 22023 and changes nothing; an unknown pack raises
-- P0002.
create or replace function pack_update(p_slug text, p_patch jsonb) returns jsonb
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

-- From 20261213000000_pack_import.sql.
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

-- The anon key reads the event log again, and the log is back in Realtime,
-- as in 20261123000000_access_realtime_cleanup.sql.
grant select on events to anon;
create policy "anon can read events"
  on events
  for select
  to anon
  using (true);

do $$
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'events'
  ) then
    alter publication supabase_realtime add table public.events;
  end if;
end;
$$;

drop index events_user_seq;
alter table events drop column user_id;
alter table items drop constraint items_user_id_dedupe_key_key;
alter table items
  drop column user_id,
  drop column vocab_pack_id,
  drop column vocab_word;

alter table language_packs
  drop column description,
  drop column price_vnd;

drop table user_word_state;
drop table user_packs;
drop table web_sessions;
drop table login_codes;
drop table devices;
drop table users;

delete from supabase_migrations.schema_migrations where version = '20261214000000';
