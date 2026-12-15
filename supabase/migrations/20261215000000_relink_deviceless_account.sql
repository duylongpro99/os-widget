-- An account whose last Mac was unlinked keeps its email, packs and word
-- state. With no Mac left to show a sign-in code, registering a Mac with that
-- email again attaches the Mac to the account without a code. An account that
-- still has a Mac needs a code from one of them, as before.
--
-- Rollback: supabase/rollback/20261215000000_relink_deviceless_account.down.sql.

create or replace function account_register(p_email text, p_name text, p_token_hash text,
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
    -- The row lock makes two Macs racing for a device-less account take turns,
    -- so only the first attaches without a code.
    select u.id into uid from public.users as u where u.email = p_email for update;
    if exists (select 1 from public.devices as d where d.user_id = uid) then
      if p_code_hash is null then
        return jsonb_build_object('error', 'email_taken');
      end if;
      uid := public.login_code_check(p_email, p_code_hash);
      if uid is null then
        return jsonb_build_object('error', 'invalid_code');
      end if;
    end if;
  end if;

  insert into public.devices (user_id, name, token_hash)
  values (uid, p_name, p_token_hash);

  select u.signal_topic into topic from public.users as u where u.id = uid;

  return jsonb_build_object('user_id', uid, 'created', created, 'signal_topic', topic);
end;
$$;
