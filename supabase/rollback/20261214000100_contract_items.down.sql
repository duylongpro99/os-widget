-- Undoes supabase/migrations/20261214000100_contract_items.sql. Run it by hand,
-- in one transaction, before the down script of 20261214000000_multi_user.sql:
--
--   psql "$SUPABASE_DB_URL" -v ON_ERROR_STOP=1 -1 -f supabase/rollback/20261214000100_contract_items.down.sql
--
-- Restoring the global unique fails while two users hold the same dedupe_key;
-- the multi_user down script deletes the other users' items, so run the delete
-- below first when that happens.
--
--   delete from items where user_id <> (select id from users where is_owner);

do $$
declare
  owner_id uuid := (select u.id from public.users as u where u.is_owner);
begin
  execute format('alter table public.items alter column user_id set default %L::uuid', owner_id);
end;
$$;

alter table items add constraint items_dedupe_key_key unique (dedupe_key);

delete from supabase_migrations.schema_migrations where version = '20261214000100';
