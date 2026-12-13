# Hosted Supabase Read-Only Diagnostics

Before running the SQL inventory, verify the project reference in the Supabase
Dashboard. The queries in `hosted_sync_readonly_audit.sql` inspect schema
catalogs only. They do not read application rows, invoke RPCs, change grants,
modify RLS, or apply migrations.

Run statements individually in the Dashboard SQL Editor. The migration-history
query should only be run if the preceding `to_regclass` check reports a
non-null relation. Save the result locally and compare versions with the SQL
migration files in `supabase/migrations/`.

Do not enable writes or run pairing against a hosted project until its QA
isolation and schema have been confirmed. Use a separate QA project with
synthetic identities and data for any write test.
