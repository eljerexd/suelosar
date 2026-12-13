-- Read-only inventory for the Supabase Dashboard SQL Editor.
-- First verify the project ref shown in the Dashboard is the intended project.
-- These statements inspect catalog metadata only: they do not select app rows,
-- invoke RPCs, change grants, alter RLS, or apply migrations.

-- 1. Check whether Supabase CLI migration history is present.
select to_regclass('supabase_migrations.schema_migrations') as migration_history;

-- Run separately only if migration_history is not null.
select version, name
from supabase_migrations.schema_migrations
order by version;

-- 2. Required PostgreSQL extensions and installed versions.
select
  available.name,
  available.default_version,
  installed.extversion as installed_version
from pg_available_extensions available
left join pg_extension installed on installed.extname = available.name
where available.name in ('pgcrypto', 'pg_cron')
order by available.name;

-- 3. Schema USAGE grants. The Data API also requires the schema to be exposed
-- in Dashboard API settings; that setting is not represented by this catalog.
select
  role_name,
  has_schema_privilege(role_name, 'public', 'USAGE') as public_schema_usage
from (values ('anon'), ('authenticated'), ('service_role')) as roles(role_name)
order by role_name;

-- 4. Required application tables and RLS state, including missing relations.
with expected(table_name) as (
  values
    ('markers'),
    ('measurements'),
    ('favorites'),
    ('settings'),
    ('sync_groups'),
    ('paired_devices'),
    ('pairing_tokens'),
    ('pairing_attempts')
)
select
  expected.table_name,
  relation.oid is not null as exists_in_public,
  relation.relrowsecurity as rls_enabled,
  relation.relforcerowsecurity as rls_forced,
  case when relation.oid is null then null
       else has_table_privilege('anon', relation.oid, 'SELECT') end as anon_select,
  case when relation.oid is null then null
       else has_table_privilege('authenticated', relation.oid, 'SELECT') end as authenticated_select,
  case when relation.oid is null then null
       else has_table_privilege('authenticated', relation.oid, 'INSERT') end as authenticated_insert,
  case when relation.oid is null then null
       else has_table_privilege('authenticated', relation.oid, 'UPDATE') end as authenticated_update,
  case when relation.oid is null then null
       else has_table_privilege('authenticated', relation.oid, 'DELETE') end as authenticated_delete
from expected
left join pg_class relation
  on relation.relnamespace = 'public'::regnamespace
 and relation.relname = expected.table_name
 and relation.relkind in ('r', 'p', 'v', 'm')
order by expected.table_name;

-- 5. RLS policy definitions on the synchronization tables.
select schemaname, tablename, policyname, permissive, roles, cmd, qual, with_check
from pg_policies
where schemaname = 'public'
  and tablename in (
    'markers', 'measurements', 'favorites', 'settings',
    'sync_groups', 'paired_devices', 'pairing_tokens', 'pairing_attempts'
  )
order by tablename, policyname;

-- 6. Pairing RPC signatures and execute privileges. Functions are not called.
select
  p.proname as function_name,
  pg_get_function_identity_arguments(p.oid) as identity_arguments,
  pg_get_function_result(p.oid) as result_type,
  p.prosecdef as security_definer,
  p.provolatile as volatility,
  has_function_privilege('anon', p.oid, 'EXECUTE') as anon_execute,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_execute
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname in (
    'current_sync_group',
    'register_sync_device',
    'create_pairing_session',
    'claim_pairing_session',
    'list_paired_devices',
    'rename_paired_device',
    'remove_paired_device'
  )
order by p.proname, identity_arguments;

-- 7. Auth user triggers relevant to automatic device registration.
select
  trg.tgname as trigger_name,
  trg.tgenabled as enabled_state,
  fn_namespace.nspname as function_schema,
  fn.proname as function_name
from pg_trigger trg
join pg_class users_table on users_table.oid = trg.tgrelid
join pg_namespace users_namespace on users_namespace.oid = users_table.relnamespace
join pg_proc fn on fn.oid = trg.tgfoid
join pg_namespace fn_namespace on fn_namespace.oid = fn.pronamespace
where not trg.tgisinternal
  and users_namespace.nspname = 'auth'
  and users_table.relname = 'users'
order by trg.tgname;
