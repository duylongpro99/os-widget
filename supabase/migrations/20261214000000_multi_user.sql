-- Accounts: every item, event, owned pack and sent or known word belongs to a
-- user. A Mac registers itself as a device of an account (gmail address, no
-- verification); the web signs in with a one-time code the Mac shows. Packs get
-- a price and a description and users add them to their library. vocab_tick
-- sends one word per due user, from that user's enabled packs, never the same
-- word twice in the user's local day and never a known word. Realtime moves
-- from the anon-readable events table to an empty broadcast on a secret topic
-- per user.
--
-- Expand only: items keeps unique (dedupe_key) and a default user_id equal to
-- the owner, so the Worker that is live while this applies keeps publishing.
-- A later contract migration removes both after the new Worker is deployed.
--
-- Everything stored so far becomes the owner's: one owner row (email null until
-- an operator runs owner_bind) takes the vocab settings, owns every published
-- pack and takes the send history of pack_words.sent_at, which is dropped.
--
-- Device tokens, session tokens and sign-in codes arrive as SHA-256 hex
-- computed by the Worker; the database never sees them in clear. A code hash is
-- sha256(user_id || ':' || code).
--
-- Rollback: supabase/rollback/20261214000000_multi_user.down.sql.

-- Tables ----------------------------------------------------------------------

create table users (
  id               uuid primary key default gen_random_uuid(),
  email            text unique check (email = lower(email)),  -- null only for the owner until bound
  is_owner         boolean not null default false,
  timezone         text not null default 'UTC',               -- IANA; validated in user_update_settings
  interval_minutes integer not null default 60 check (interval_minutes between 5 and 1440),
  vocab_enabled    boolean not null default true,
  signal_topic     text not null unique default encode(extensions.gen_random_bytes(16), 'hex'),
  last_sent_at     timestamptz,
  next_check_at    timestamptz,                               -- null: check on the next tick
  created_at       timestamptz not null default now()
);
create unique index users_one_owner on users (is_owner) where is_owner;
create index users_next_check on users (next_check_at nulls first) where vocab_enabled;

create table devices (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null references users on delete cascade,
  name          text not null,
  token_hash    text not null unique check (token_hash ~ '^[0-9a-f]{64}$'),
  created_at    timestamptz not null default now(),
  last_used_at  timestamptz
);
create index devices_user on devices (user_id);

-- At most one live code per user: issuing a new one replaces the old one.
create table login_codes (
  user_id     uuid primary key references users on delete cascade,
  code_hash   text not null,
  expires_at  timestamptz not null,
  failed      integer not null default 0
);

create table web_sessions (
  token_hash  text primary key check (token_hash ~ '^[0-9a-f]{64}$'),
  user_id     uuid not null references users on delete cascade,
  expires_at  timestamptz not null,
  created_at  timestamptz not null default now()
);
create index web_sessions_user on web_sessions (user_id);

create table user_packs (
  user_id      uuid references users on delete cascade,
  pack_id      uuid references language_packs on delete cascade,
  enabled      boolean not null default true,
  acquired_at  timestamptz not null default now(),
  primary key (user_id, pack_id)
);
create index user_packs_pack on user_packs (pack_id);

-- When a user last received a word, and whether they know it.
create table user_word_state (
  user_id       uuid not null references users on delete cascade,
  pack_id       uuid not null,
  word          text not null,
  last_sent_at  timestamptz,
  known_at      timestamptz,
  primary key (user_id, pack_id, word),
  foreign key (pack_id, word) references pack_words (pack_id, word) on delete cascade
);
create index user_word_state_pack_word on user_word_state (pack_id, word);

alter table language_packs
  add column description text not null default '',
  add column price_vnd integer not null default 0 check (price_vnd >= 0);

-- Same two layers as the other tables: no table privileges for client roles,
-- and RLS on with no policies. Only the service role (the Worker) reaches them.
revoke all on users from anon, authenticated;
revoke all on devices from anon, authenticated;
revoke all on login_codes from anon, authenticated;
revoke all on web_sessions from anon, authenticated;
revoke all on user_packs from anon, authenticated;
revoke all on user_word_state from anon, authenticated;
alter table users enable row level security;
alter table devices enable row level security;
alter table login_codes enable row level security;
alter table web_sessions enable row level security;
alter table user_packs enable row level security;
alter table user_word_state enable row level security;

-- The owner -------------------------------------------------------------------

-- The owner row takes the global vocab settings. A value of the wrong type
-- falls back to the column default, the interval is clamped to 5..1440 and an
-- unreadable last send counts as never sent. The owner owns and enables every
-- published pack.
do $$
declare
  cfg        jsonb;
  v          jsonb;
  interval_m integer := 60;
  enabled    boolean := true;
  last_sent  timestamptz;
  owner_id   uuid;
begin
  select coalesce(jsonb_object_agg(s.key, s.value), '{}')
  into cfg
  from public.settings as s
  where s.key in ('vocab_enabled', 'vocab_interval_minutes', 'vocab_last_sent_at');

  v := cfg -> 'vocab_interval_minutes';
  if jsonb_typeof(v) = 'number' then
    interval_m := least(greatest(round(v::numeric), 5), 1440)::integer;
  end if;

  v := cfg -> 'vocab_enabled';
  if jsonb_typeof(v) = 'boolean' then
    enabled := v::boolean;
  end if;

  v := cfg -> 'vocab_last_sent_at';
  if jsonb_typeof(v) = 'string' then
    begin
      last_sent := (v #>> '{}')::timestamptz;
    exception when others then
      last_sent := null;
    end;
  end if;

  insert into public.users (email, is_owner, interval_minutes, vocab_enabled, last_sent_at)
  values (null, true, interval_m, enabled, last_sent)
  returning id into owner_id;

  insert into public.user_packs (user_id, pack_id, enabled)
  select owner_id, p.id, true
  from public.language_packs as p
  where p.status = 'published';
end;
$$;

-- Items and events by user ------------------------------------------------------

alter table items
  add column user_id uuid references users on delete cascade,
  add column vocab_pack_id uuid,
  add column vocab_word text;

alter table events add column user_id uuid;

do $$
declare
  owner_id uuid := (select u.id from public.users as u where u.is_owner);
begin
  -- No writer may add an item or an event between the backfill and not null.
  -- The lock lasts until the migration commits.
  lock table public.items, public.events in exclusive mode;

  update public.items set user_id = owner_id;

  -- Until the contract migration, an insert that names no user (the Worker
  -- live while this applies) publishes to the owner.
  execute format('alter table public.items alter column user_id set default %L::uuid', owner_id);

  update public.events as e
  set user_id = coalesce((select i.user_id from public.items as i where i.id = e.item_id), owner_id);
end;
$$;

alter table items alter column user_id set not null;
alter table events alter column user_id set not null;

-- The composite unique is what the new Worker upserts on; the old single
-- column unique stays for the live Worker until the contract migration.
alter table items add constraint items_user_id_dedupe_key_key unique (user_id, dedupe_key);
create index events_user_seq on events (user_id, seq);

-- Which pack word a sent card shows, so the Mac can mark it known. A word that
-- is in several packs goes to the pack that sent it last.
update items as i
set vocab_word = lower(btrim(i.body ->> 'word')),
    vocab_pack_id = (select w.pack_id
                     from pack_words as w
                     where w.word = lower(btrim(i.body ->> 'word'))
                     order by w.sent_at desc nulls last, w.pack_id
                     limit 1)
where i.kind = 'vocab'
  and i.source = 'vocab-cron';

-- Send history: pack_words.sent_at becomes the owner's state ----------------------

insert into user_word_state (user_id, pack_id, word, last_sent_at)
select (select u.id from users as u where u.is_owner), w.pack_id, w.word, w.sent_at
from pack_words as w
where w.sent_at is not null;

drop index pack_words_sent_at;
alter table pack_words drop column sent_at;

-- Events carry the user; every new event signals that user's topic ----------------

create or replace function record_item_event() returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    insert into public.events (type, item_id, user_id) values ('item.created', new.id, new.user_id);
    return new;
  end if;

  if old.read_at is null and new.read_at is not null then
    insert into public.events (type, item_id, user_id) values ('item.read', new.id, new.user_id);
  elsif old.read_at is not null and new.read_at is null then
    insert into public.events (type, item_id, user_id) values ('item.unread', new.id, new.user_id);
  end if;

  if old.deleted_at is null and new.deleted_at is not null then
    insert into public.events (type, item_id, user_id) values ('item.deleted', new.id, new.user_id);
  end if;

  return new;
end;
$$;

-- An empty broadcast on the user's secret topic tells their Macs to fetch
-- events through the Worker. The payload is empty, so a leaked topic reveals
-- only that something changed. security definer lets the trigger write to
-- realtime whatever role inserts the event. A failed signal must never fail
-- the item write: it is logged as a warning, and clients catch up on their
-- next sync.
create function events_signal() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  topic text;
begin
  begin
    select u.signal_topic into topic from public.users as u where u.id = new.user_id;
    if topic is not null then
      perform realtime.send('{}'::jsonb, 'signal', 'u:' || topic, false);
    end if;
  exception when others then
    raise warning 'events_signal failed for event %: %', new.seq, sqlerrm;
  end;
  return null;
end;
$$;

create trigger events_signal
  after insert on events
  for each row execute function events_signal();

-- The anon key no longer reads the event log, and the log leaves Realtime:
-- every client signal is now the per-user broadcast above.
revoke select on events from anon;
drop policy if exists "anon can read events" on events;

do $$
begin
  if exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'events'
  ) then
    alter publication supabase_realtime drop table public.events;
  end if;
end;
$$;

-- Accounts and devices ----------------------------------------------------------

-- The user whose live code for p_email matches p_code_hash. A match deletes the
-- code (one use). A mismatch on a live code counts a failure, and the fifth
-- failure deletes the code. An expired code is deleted. Null for every failure,
-- so the caller cannot tell a wrong email from a wrong or expired code.
create function login_code_check(p_email text, p_code_hash text) returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  c public.login_codes%rowtype;
begin
  select lc.* into c
  from public.login_codes as lc
  join public.users as u on u.id = lc.user_id
  where u.email = p_email
  for update of lc;

  if not found then
    return null;
  end if;

  if c.expires_at <= now() then
    delete from public.login_codes where user_id = c.user_id;
    return null;
  end if;

  if c.code_hash = p_code_hash then
    delete from public.login_codes where user_id = c.user_id;
    return c.user_id;
  end if;

  if c.failed + 1 >= 5 then
    delete from public.login_codes where user_id = c.user_id;
  else
    update public.login_codes set failed = failed + 1 where user_id = c.user_id;
  end if;
  return null;
end;
$$;

-- Registers a Mac. An unknown email creates the user (never an owner) and the
-- device: {user_id, created: true, signal_topic}. A known email adds the device
-- only with a live code from one of that user's Macs, checked as
-- login_code_check does: {user_id, created: false, signal_topic}; without a
-- code {error: "email_taken"}, with a wrong one {error: "invalid_code"}.
create function account_register(p_email text, p_name text, p_token_hash text,
                                 p_code_hash text default null) returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  uid      uuid;
  created  boolean := false;
  topic    text;
begin
  insert into public.users (email, is_owner)
  values (p_email, false)
  on conflict (email) do nothing
  returning id into uid;

  if uid is not null then
    created := true;
  else
    if p_code_hash is null then
      return jsonb_build_object('error', 'email_taken');
    end if;
    uid := public.login_code_check(p_email, p_code_hash);
    if uid is null then
      return jsonb_build_object('error', 'invalid_code');
    end if;
  end if;

  insert into public.devices (user_id, name, token_hash)
  values (uid, p_name, p_token_hash);

  select u.signal_topic into topic from public.users as u where u.id = uid;

  return jsonb_build_object('user_id', uid, 'created', created, 'signal_topic', topic);
end;
$$;

-- Operator step: gives the unbound owner row its email. Binding the same email
-- again does nothing. Raises when the owner is bound to another email or
-- another user already has this one.
create function owner_bind(p_email text) returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  o public.users%rowtype;
begin
  select * into o from public.users as u where u.is_owner for update;
  if not found then
    raise exception 'there is no owner row' using errcode = 'P0002';
  end if;

  if o.email = p_email then
    return;
  end if;
  if o.email is not null then
    raise exception 'the owner is already bound to another email' using errcode = '22023';
  end if;
  if exists (select 1 from public.users as u where u.email = p_email) then
    raise exception 'another user already has the email %', p_email using errcode = '23505';
  end if;

  update public.users set email = p_email where id = o.id;
end;
$$;

-- The user of a device token, or null. last_used_at is written at most once a
-- day, so the hot path of every request does not always write.
create function device_user(p_token_hash text) returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  d public.devices%rowtype;
begin
  select * into d from public.devices as x where x.token_hash = p_token_hash;
  if not found then
    return null;
  end if;

  if d.last_used_at is null or d.last_used_at < now() - interval '1 day' then
    update public.devices set last_used_at = now() where id = d.id;
  end if;
  return d.user_id;
end;
$$;

-- Unlinks the calling Mac and signs its account out on the web, so a web
-- session opened with a code read off this Mac ends with it.
create function device_delete(p_token_hash text) returns void
language sql
security invoker
set search_path = ''
as $$
  with gone as (
    delete from public.devices where token_hash = p_token_hash returning user_id
  )
  delete from public.web_sessions as s using gone where s.user_id = gone.user_id;
$$;

-- Replaces the user's live code with a new one and a fresh failure count.
create function login_code_issue(p_user uuid, p_code_hash text, p_expires_at timestamptz) returns void
language sql
security invoker
set search_path = ''
as $$
  insert into public.login_codes (user_id, code_hash, expires_at, failed)
  values (p_user, p_code_hash, p_expires_at, 0)
  on conflict (user_id) do update
    set code_hash = excluded.code_hash,
        expires_at = excluded.expires_at,
        failed = 0;
$$;

-- Web sessions ----------------------------------------------------------------

create function web_session_start(p_user uuid, p_token_hash text, p_expires_at timestamptz) returns void
language sql
security invoker
set search_path = ''
as $$
  insert into public.web_sessions (token_hash, user_id, expires_at)
  values (p_token_hash, p_user, p_expires_at);
$$;

-- The user of a live session, or null; an expired row counts as absent.
create function web_session_user(p_token_hash text) returns uuid
language sql
stable
security invoker
set search_path = ''
as $$
  select s.user_id
  from public.web_sessions as s
  where s.token_hash = p_token_hash
    and s.expires_at > now();
$$;

create function web_session_end(p_token_hash text) returns void
language sql
security invoker
set search_path = ''
as $$
  delete from public.web_sessions where token_hash = p_token_hash;
$$;

-- User settings -----------------------------------------------------------------

-- Changes the keys of p_patch, which may only be vocab_enabled (boolean),
-- interval_minutes (whole number, 5..1440) and timezone (an IANA name Postgres
-- knows). Bad input raises 22023 and changes nothing; an unknown user raises
-- P0002. The next tick looks at the user again.
create function user_update_settings(p_user uuid, p_patch jsonb) returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  k text;
  v jsonb;
begin
  if p_patch is null or jsonb_typeof(p_patch) <> 'object' then
    raise exception 'the patch must be a JSON object' using errcode = '22023';
  end if;

  for k in select jsonb_object_keys(p_patch) loop
    if k not in ('vocab_enabled', 'interval_minutes', 'timezone') then
      raise exception 'unknown key: %', k using errcode = '22023';
    end if;
  end loop;

  v := p_patch -> 'vocab_enabled';
  if v is not null and jsonb_typeof(v) <> 'boolean' then
    raise exception 'vocab_enabled must be true or false' using errcode = '22023';
  end if;

  v := p_patch -> 'interval_minutes';
  if v is not null and not (case when jsonb_typeof(v) = 'number'
                                 then v::numeric = trunc(v::numeric) and v::numeric between 5 and 1440
                                 else false end) then
    raise exception 'interval_minutes must be a whole number from 5 to 1440' using errcode = '22023';
  end if;

  v := p_patch -> 'timezone';
  if v is not null and not (jsonb_typeof(v) = 'string'
                            and exists (select 1 from pg_catalog.pg_timezone_names as t
                                        where t.name = v #>> '{}')) then
    raise exception 'timezone must be an IANA time zone name' using errcode = '22023';
  end if;

  update public.users as u
  set vocab_enabled    = coalesce((p_patch ->> 'vocab_enabled')::boolean, u.vocab_enabled),
      interval_minutes = coalesce((p_patch ->> 'interval_minutes')::numeric::integer, u.interval_minutes),
      timezone         = coalesce(p_patch ->> 'timezone', u.timezone),
      next_check_at    = null
  where u.id = p_user;

  if not found then
    raise exception 'unknown user' using errcode = 'P0002';
  end if;
end;
$$;

-- Store and library ---------------------------------------------------------------

-- What a pack can send, as the store shows it: {total, kinds: {word, phrase,
-- idiom, collocation}}. Only done words count. A stored entry without a kind is
-- a word.
create function store_counts(p_pack uuid) returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select jsonb_build_object(
           'total', (select count(*) from public.pack_words as w
                     where w.pack_id = p_pack and w.enrich_status = 'done'),
           'kinds', (select jsonb_object_agg(k.kind, (
                       select count(*) from public.pack_words as w
                       where w.pack_id = p_pack and w.enrich_status = 'done'
                         and coalesce(w.entry ->> 'kind', 'word') = k.kind))
                     from unnest(array['word', 'phrase', 'idiom', 'collocation']) as k(kind)));
$$;

-- Every published pack, ordered by name, as the store shows it:
-- [{id, slug, name, source_lang, target_langs, description, price_vnd, counts (store_counts),
--   owned, enabled}]. enabled is false for a pack the user does not own.
create function store_list(p_user uuid) returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', p.id,
           'slug', p.slug,
           'name', p.name,
           'source_lang', p.source_lang,
           'target_langs', to_jsonb(p.target_langs),
           'description', p.description,
           'price_vnd', p.price_vnd,
           'counts', public.store_counts(p.id),
           'owned', up.pack_id is not null,
           'enabled', coalesce(up.enabled, false))
         order by p.name, p.slug), '[]'::jsonb)
  from public.language_packs as p
  left join public.user_packs as up on up.pack_id = p.id and up.user_id = p_user
  where p.status = 'published';
$$;

-- One published pack as store_list shows it, plus sources and up to six sample
-- bodies (pack_word_body of the first done words by word). Null for an unknown
-- slug or a draft.
create function store_pack(p_user uuid, p_slug text) returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select jsonb_build_object(
           'id', p.id,
           'slug', p.slug,
           'name', p.name,
           'source_lang', p.source_lang,
           'target_langs', to_jsonb(p.target_langs),
           'description', p.description,
           'price_vnd', p.price_vnd,
           'counts', public.store_counts(p.id),
           'owned', up.pack_id is not null,
           'enabled', coalesce(up.enabled, false),
           'sources', p.sources,
           'samples', coalesce((
             select jsonb_agg(public.pack_word_body(s.pack_id, s.word) order by s.word)
             from (select w.pack_id, w.word
                   from public.pack_words as w
                   where w.pack_id = p.id
                     and w.enrich_status = 'done'
                   order by w.word
                   limit 6) as s), '[]'::jsonb))
  from public.language_packs as p
  left join public.user_packs as up on up.pack_id = p.id and up.user_id = p_user
  where p.slug = p_slug
    and p.status = 'published';
$$;

-- Adds a free published pack to the user's library, enabled. Returns
--   ok            added, or already owned
--   not_found     no published pack has this id
--   not_for_sale  the pack has a price (no payment yet)
create function user_acquire_pack(p_user uuid, p_pack uuid) returns text
language plpgsql
security invoker
set search_path = ''
as $$
declare
  price integer;
begin
  select p.price_vnd into price
  from public.language_packs as p
  where p.id = p_pack
    and p.status = 'published';

  if not found then
    return 'not_found';
  end if;

  if exists (select 1 from public.user_packs as up where up.user_id = p_user and up.pack_id = p_pack) then
    return 'ok';
  end if;

  if price > 0 then
    return 'not_for_sale';
  end if;

  insert into public.user_packs (user_id, pack_id)
  values (p_user, p_pack)
  on conflict do nothing;

  update public.users set next_check_at = null where id = p_user;
  return 'ok';
end;
$$;

-- Turns an owned pack on or off. A pack the user does not own raises 22023.
create function user_set_pack(p_user uuid, p_pack uuid, p_enabled boolean) returns void
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if p_enabled is null then
    raise exception 'enabled must be true or false' using errcode = '22023';
  end if;

  update public.user_packs
  set enabled = p_enabled
  where user_id = p_user
    and pack_id = p_pack;

  if not found then
    raise exception 'the user does not own this pack' using errcode = '22023';
  end if;

  update public.users set next_check_at = null where id = p_user;
end;
$$;

-- Words -------------------------------------------------------------------------

-- The user's words, newest first: [{pack_id, source_lang, word, gloss, sent_at,
-- known_at}]. word is the key; gloss is the done gloss of the pack's first
-- target language, else the first source definition.
--   recent  sent in the last 7 days and not known
--   known   marked known
-- Another filter raises 22023.
create function user_words(p_user uuid, p_filter text) returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
begin
  if p_filter is null or p_filter not in ('recent', 'known') then
    raise exception 'filter must be recent or known' using errcode = '22023';
  end if;

  return (
    select coalesce(jsonb_agg(jsonb_build_object(
             'pack_id', s.pack_id,
             'source_lang', p.source_lang,
             'word', s.word,
             'gloss', coalesce(
               (select t.gloss from public.pack_word_translations as t
                where t.pack_id = s.pack_id and t.word = s.word
                  and t.lang = p.target_langs[1] and t.status = 'done'),
               w.entry #>> '{meanings,0,definition}'),
             'sent_at', s.last_sent_at,
             'known_at', s.known_at)
           order by case when p_filter = 'known' then s.known_at else s.last_sent_at end desc,
                    s.word), '[]'::jsonb)
    from public.user_word_state as s
    join public.pack_words as w on w.pack_id = s.pack_id and w.word = s.word
    join public.language_packs as p on p.id = s.pack_id
    where s.user_id = p_user
      and case when p_filter = 'known'
               then s.known_at is not null
               else s.known_at is null and s.last_sent_at >= now() - interval '7 days' end
  );
end;
$$;

-- Marks a word known (known_at = now) or unknown again. The word is matched
-- trimmed and lower-cased; a word the pack lacks raises 22023. Unmarking lets
-- the next tick look at the user again, since a word came back.
create function user_mark_known(p_user uuid, p_pack uuid, p_word text, p_known boolean) returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  w text := lower(btrim(p_word));
begin
  if p_known is null then
    raise exception 'known must be true or false' using errcode = '22023';
  end if;
  if not exists (select 1 from public.pack_words as x where x.pack_id = p_pack and x.word = w) then
    raise exception 'the pack has no such word' using errcode = '22023';
  end if;

  if p_known then
    -- Only an owned pack: the known list shows glosses, so marking words of a
    -- pack the user does not own would reveal its content.
    if not exists (select 1 from public.user_packs as up where up.user_id = p_user and up.pack_id = p_pack) then
      raise exception 'the user does not own this pack' using errcode = '22023';
    end if;
    insert into public.user_word_state (user_id, pack_id, word, known_at)
    values (p_user, p_pack, w, now())
    on conflict (user_id, pack_id, word) do update set known_at = excluded.known_at;
  else
    update public.user_word_state
    set known_at = null
    where user_id = p_user
      and pack_id = p_pack
      and word = w;
    update public.users set next_check_at = null where id = p_user;
  end if;
end;
$$;

-- Marks known the word a vocab card of this user shows. False when the item is
-- not the user's, is not a vocab card, or its word is no longer in the pack.
create function item_mark_known(p_user uuid, p_item_id text) returns boolean
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_pack  uuid;
  v_word  text;
begin
  select i.vocab_pack_id, i.vocab_word into v_pack, v_word
  from public.items as i
  where i.id = p_item_id
    and i.user_id = p_user;

  if v_pack is null or v_word is null
     or not exists (select 1 from public.pack_words as w where w.pack_id = v_pack and w.word = v_word) then
    return false;
  end if;

  -- The card already gave the user this word, so no ownership check here.
  insert into public.user_word_state (user_id, pack_id, word, known_at)
  values (p_user, v_pack, v_word, now())
  on conflict (user_id, pack_id, word) do update set known_at = excluded.known_at;
  return true;
end;
$$;

-- Admin -------------------------------------------------------------------------

-- Every user, oldest first: [{id, email, is_owner, created_at, devices, packs,
-- last_sent_at}].
create function admin_users() returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', u.id,
           'email', u.email,
           'is_owner', u.is_owner,
           'created_at', u.created_at,
           'devices', (select count(*) from public.devices as d where d.user_id = u.id),
           'packs', (select count(*) from public.user_packs as up where up.user_id = u.id),
           'last_sent_at', u.last_sent_at)
         order by u.created_at, u.id), '[]'::jsonb)
  from public.users as u;
$$;

-- Changes the keys of p_patch, which may only be name, target_langs, status,
-- sources, description and price_vnd, and returns the pack as pack_info does.
-- An unknown key or a value of the wrong JSON type raises 22023 and changes
-- nothing; an unknown pack raises P0002.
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
    if k not in ('name', 'target_langs', 'status', 'sources', 'description', 'price_vnd') then
      raise exception 'unknown key: %', k using errcode = '22023';
    end if;
  end loop;

  if p_patch ? 'name' and jsonb_typeof(p_patch -> 'name') <> 'string' then
    raise exception 'name must be a string' using errcode = '22023';
  end if;
  if p_patch ? 'status' and jsonb_typeof(p_patch -> 'status') <> 'string' then
    raise exception 'status must be a string' using errcode = '22023';
  end if;
  if p_patch ? 'description' and jsonb_typeof(p_patch -> 'description') <> 'string' then
    raise exception 'description must be a string' using errcode = '22023';
  end if;
  if p_patch ? 'price_vnd'
     and not (case when jsonb_typeof(p_patch -> 'price_vnd') = 'number'
                   then (p_patch ->> 'price_vnd')::numeric = trunc((p_patch ->> 'price_vnd')::numeric)
                        and (p_patch ->> 'price_vnd')::numeric between 0 and 2147483647
                   else false end) then
    raise exception 'price_vnd must be a whole number of at least 0' using errcode = '22023';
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
      description  = case when p_patch ? 'description' then p_patch ->> 'description' else p.description end,
      price_vnd    = case when p_patch ? 'price_vnd' then (p_patch ->> 'price_vnd')::numeric::integer else p.price_vnd end,
      updated_at   = now()
  where p.slug = p_slug;

  if not found then
    raise exception 'no pack has the slug %', p_slug using errcode = 'P0002';
  end if;

  return public.pack_info(p_slug);
end;
$$;

-- Sending -----------------------------------------------------------------------

-- Sends one word to one user now, without checking whether the user is due
-- (vocab_tick decides that). Returns one of
--   {status: "sent", word, pack_id, item_id, warnings}
--   {status: "exhausted_today", next_check_at, warnings}  no word left today,
--       also when no owned pack is enabled; the user is not looked at again
--       before the next local midnight
--   {status: "duplicate", word, warnings}  an item with this dedupe_key
--       already exists; nothing changes
-- A candidate is an enriched word of a published pack the user owns and
-- enabled, not known and not sent since the start of the user's local day;
-- never-sent words go first. Item priority and ttl come from settings; warnings
-- lists the settings keys that were invalid and replaced by their default.
create function vocab_tick_user(p_user uuid, p_now timestamptz default now()) returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  warnings     text[] := '{}';
  v            jsonb;
  prio         text := 'normal';
  ttl_s        integer := 86400;
  tz           text;
  local_day    timestamp;
  day_start    timestamptz;
  next_day     timestamptz;
  picked_pack  uuid;
  picked_word  text;
  slug         text;
  body         jsonb;
  first_def    text;
  new_id       text;
begin
  select u.timezone into tz from public.users as u where u.id = p_user for update;
  if not found then
    raise exception 'unknown user' using errcode = 'P0002';
  end if;

  select s.value into v from public.settings as s where s.key = 'vocab_priority';
  if v is not null then
    if jsonb_typeof(v) = 'string' and v #>> '{}' in ('low', 'normal', 'high') then
      prio := v #>> '{}';
    else
      warnings := array_append(warnings, 'vocab_priority');
    end if;
  end if;

  select s.value into v from public.settings as s where s.key = 'vocab_item_ttl_seconds';
  if v is not null then
    if (case when jsonb_typeof(v) = 'number'
            then v::numeric = trunc(v::numeric) and v::numeric between 1 and 31536000  -- at most one year
            else false end) then
      ttl_s := v::integer;
    else
      warnings := array_append(warnings, 'vocab_item_ttl_seconds');
    end if;
  end if;

  local_day := date_trunc('day', p_now at time zone tz);
  day_start := local_day at time zone tz;
  next_day := (local_day + interval '1 day') at time zone tz;

  select w.pack_id, w.word, p.slug into picked_pack, picked_word, slug
  from public.pack_words as w
  join public.language_packs as p on p.id = w.pack_id
  join public.user_packs as up on up.pack_id = w.pack_id and up.user_id = p_user
  left join public.user_word_state as s
    on s.user_id = p_user and s.pack_id = w.pack_id and s.word = w.word
  where up.enabled
    and p.status = 'published'
    and w.enrich_status = 'done'
    and s.known_at is null
    and (s.last_sent_at is null or s.last_sent_at < day_start)
  order by s.last_sent_at nulls first, random()
  limit 1;

  if not found then
    update public.users set next_check_at = next_day where id = p_user;
    return jsonb_build_object('status', 'exhausted_today', 'next_check_at', next_day,
                              'warnings', to_jsonb(warnings));
  end if;

  body := public.pack_word_body(picked_pack, picked_word);
  first_def := body #>> '{meanings,0,definition}';

  insert into public.items (id, user_id, kind, source, priority, title, summary, body, dedupe_key,
                            expires_at, vocab_pack_id, vocab_word)
  values (
    gen_random_uuid()::text,
    p_user,
    'vocab',
    'vocab-cron',
    prio,
    body ->> 'word',
    '(' || coalesce(body ->> 'pos', body ->> 'kind') || ') ' || left(first_def, 140),
    body,
    'vocab:' || slug || ':' || picked_word || ':' || to_char(p_now at time zone 'UTC', 'YYYYMMDD"T"HH24MI'),
    p_now + make_interval(secs => ttl_s),
    picked_pack,
    picked_word
  )
  -- No conflict target: until the contract migration drops it, the global
  -- unique on dedupe_key also catches another user who got the same word in
  -- the same minute. That user is simply tried again on the next tick.
  on conflict do nothing
  returning id into new_id;

  if new_id is null then
    return jsonb_build_object('status', 'duplicate', 'word', picked_word,
                              'warnings', to_jsonb(warnings));
  end if;

  insert into public.user_word_state (user_id, pack_id, word, last_sent_at)
  values (p_user, picked_pack, picked_word, p_now)
  on conflict (user_id, pack_id, word) do update set last_sent_at = excluded.last_sent_at;

  update public.users set last_sent_at = p_now, next_check_at = null where id = p_user;

  return jsonb_build_object(
    'status', 'sent',
    'word', picked_word,
    'pack_id', picked_pack,
    'item_id', new_id,
    'warnings', to_jsonb(warnings)
  );
end;
$$;

-- One cron run, in one transaction: sends to at most 50 due users. A user is
-- due when sending is on, next_check_at has passed (or is null) and the
-- interval since the last send has elapsed, with one minute of slack for cron
-- jitter. Returns {status: "ok", sent, exhausted_today, not_due, warnings}:
-- not_due counts the users with sending on that were not due, warnings the
-- invalid settings keys reported by the sends.
create or replace function vocab_tick() returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  uid        uuid;
  r          jsonb;
  n_sent     integer := 0;
  n_done     integer := 0;
  n_not_due  integer;
  warnings   jsonb := '[]'::jsonb;
begin
  -- Overlapping runs wait for each other instead of sending twice.
  perform pg_advisory_xact_lock(hashtext('os-widget.vocab_tick'));

  select count(*) into n_not_due
  from public.users as u
  where u.vocab_enabled
    and exists (select 1 from public.user_packs as up where up.user_id = u.id and up.enabled)
    and not ((u.next_check_at is null or u.next_check_at <= now())
             and (u.last_sent_at is null
                  or u.last_sent_at <= now() - make_interval(mins => u.interval_minutes) + interval '1 minute'));

  for uid in
    select u.id
    from public.users as u
    where u.vocab_enabled
      -- A user with no enabled pack has nothing to send; leaving them out keeps
      -- accounts that never took a pack from filling the 50 places.
      and exists (select 1 from public.user_packs as up where up.user_id = u.id and up.enabled)
      and (u.next_check_at is null or u.next_check_at <= now())
      and (u.last_sent_at is null
           or u.last_sent_at <= now() - make_interval(mins => u.interval_minutes) + interval '1 minute')
    order by u.next_check_at nulls first, u.last_sent_at nulls first
    limit 50
  loop
    r := public.vocab_tick_user(uid);
    if r ->> 'status' = 'sent' then
      n_sent := n_sent + 1;
    elsif r ->> 'status' = 'exhausted_today' then
      n_done := n_done + 1;
    end if;
    select coalesce(jsonb_agg(distinct x), '[]'::jsonb) into warnings
    from jsonb_array_elements_text(warnings || (r -> 'warnings')) as x;
  end loop;

  return jsonb_build_object(
    'status', 'ok',
    'sent', n_sent,
    'exhausted_today', n_done,
    'not_due', n_not_due,
    'warnings', warnings
  );
end;
$$;

-- The global vocab settings now live on each user row.
delete from settings
where key in ('vocab_enabled', 'vocab_interval_minutes', 'vocab_when_exhausted', 'vocab_last_sent_at');

-- Purge also drops dead sign-in codes and sessions. Same comment as in
-- 20261123000000_access_realtime_cleanup.sql otherwise.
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

  delete from public.login_codes
  where expires_at < now();

  delete from public.web_sessions
  where expires_at < now();
end;
$$;

-- Privileges --------------------------------------------------------------------

-- Postgres grants execute to public by default, and PostgREST would expose the
-- functions to the anon key. Only the Worker's service role may call them.
-- Replaced functions (record_item_event, pack_update, vocab_tick,
-- purge_old_rows) keep the grants they had.
revoke execute on function public.events_signal() from public, anon, authenticated;
revoke execute on function public.login_code_check(text, text) from public, anon, authenticated;
revoke execute on function public.account_register(text, text, text, text) from public, anon, authenticated;
revoke execute on function public.owner_bind(text) from public, anon, authenticated;
revoke execute on function public.device_user(text) from public, anon, authenticated;
revoke execute on function public.device_delete(text) from public, anon, authenticated;
revoke execute on function public.login_code_issue(uuid, text, timestamptz) from public, anon, authenticated;
revoke execute on function public.web_session_start(uuid, text, timestamptz) from public, anon, authenticated;
revoke execute on function public.web_session_user(text) from public, anon, authenticated;
revoke execute on function public.web_session_end(text) from public, anon, authenticated;
revoke execute on function public.user_update_settings(uuid, jsonb) from public, anon, authenticated;
revoke execute on function public.store_counts(uuid) from public, anon, authenticated;
revoke execute on function public.store_list(uuid) from public, anon, authenticated;
revoke execute on function public.store_pack(uuid, text) from public, anon, authenticated;
revoke execute on function public.user_acquire_pack(uuid, uuid) from public, anon, authenticated;
revoke execute on function public.user_set_pack(uuid, uuid, boolean) from public, anon, authenticated;
revoke execute on function public.user_words(uuid, text) from public, anon, authenticated;
revoke execute on function public.user_mark_known(uuid, uuid, text, boolean) from public, anon, authenticated;
revoke execute on function public.item_mark_known(uuid, text) from public, anon, authenticated;
revoke execute on function public.admin_users() from public, anon, authenticated;
revoke execute on function public.vocab_tick_user(uuid, timestamptz) from public, anon, authenticated;
grant execute on function public.login_code_check(text, text) to service_role;
grant execute on function public.account_register(text, text, text, text) to service_role;
grant execute on function public.owner_bind(text) to service_role;
grant execute on function public.device_user(text) to service_role;
grant execute on function public.device_delete(text) to service_role;
grant execute on function public.login_code_issue(uuid, text, timestamptz) to service_role;
grant execute on function public.web_session_start(uuid, text, timestamptz) to service_role;
grant execute on function public.web_session_user(text) to service_role;
grant execute on function public.web_session_end(text) to service_role;
grant execute on function public.user_update_settings(uuid, jsonb) to service_role;
grant execute on function public.store_counts(uuid) to service_role;
grant execute on function public.store_list(uuid) to service_role;
grant execute on function public.store_pack(uuid, text) to service_role;
grant execute on function public.user_acquire_pack(uuid, uuid) to service_role;
grant execute on function public.user_set_pack(uuid, uuid, boolean) to service_role;
grant execute on function public.user_words(uuid, text) to service_role;
grant execute on function public.user_mark_known(uuid, uuid, text, boolean) to service_role;
grant execute on function public.item_mark_known(uuid, text) to service_role;
grant execute on function public.admin_users() to service_role;
grant execute on function public.vocab_tick_user(uuid, timestamptz) to service_role;
