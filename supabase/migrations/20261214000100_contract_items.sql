-- Contract after the multi-user Worker is live: an item must name its user,
-- and dedupe_key is unique per user only, through items_user_id_dedupe_key_key.
--
-- Rollback: supabase/rollback/20261214000100_contract_items.down.sql.

alter table items alter column user_id drop default;
alter table items drop constraint items_dedupe_key_key;
