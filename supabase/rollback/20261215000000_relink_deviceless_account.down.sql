-- Undoes supabase/migrations/20261215000000_relink_deviceless_account.sql:
-- registering with the email of an existing account needs a sign-in code again,
-- even when the account has no Mac left.
--
--   psql "$SUPABASE_DB_URL" -v ON_ERROR_STOP=1 -1 -f supabase/rollback/20261215000000_relink_deviceless_account.down.sql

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
