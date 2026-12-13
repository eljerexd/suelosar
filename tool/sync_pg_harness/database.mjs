import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import path from 'node:path';

const migrations = [
  '202607150001_sync_schema.sql',
  '202607160001_device_pairing.sql',
  '202607190001_reactivate_removed_sync_device.sql',
  '202611260001_pairing_expiration_error.sql',
];

export async function applyLocalMigrations(client, repoRoot) {
  await client.query(`
    DO $roles$
    BEGIN
      CREATE ROLE anon NOLOGIN;
    EXCEPTION WHEN duplicate_object THEN NULL;
    END $roles$;
    DO $roles$
    BEGIN
      CREATE ROLE authenticated NOLOGIN;
    EXCEPTION WHEN duplicate_object THEN NULL;
    END $roles$;
    CREATE SCHEMA IF NOT EXISTS extensions;
    CREATE SCHEMA IF NOT EXISTS auth;
    CREATE SCHEMA IF NOT EXISTS cron;
    CREATE TABLE IF NOT EXISTS auth.users (
      id uuid PRIMARY KEY,
      raw_user_meta_data jsonb NOT NULL DEFAULT '{}'::jsonb,
      created_at timestamptz NOT NULL DEFAULT now(),
      updated_at timestamptz NOT NULL DEFAULT now()
    );
    ALTER TABLE auth.users
      ADD COLUMN IF NOT EXISTS created_at timestamptz NOT NULL DEFAULT now(),
      ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();
    CREATE OR REPLACE FUNCTION auth.uid()
    RETURNS uuid
    LANGUAGE sql STABLE
    AS $auth_uid$
      SELECT coalesce(
        nullif(current_setting('request.jwt.claim.sub', true), ''),
        nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub'
      )::uuid;
    $auth_uid$;
    GRANT USAGE ON SCHEMA auth TO anon, authenticated;
    GRANT EXECUTE ON FUNCTION auth.uid() TO anon, authenticated;
    CREATE OR REPLACE FUNCTION cron.schedule(text, text, text)
    RETURNS bigint
    LANGUAGE sql
    AS $cron_stub$ SELECT 1::bigint $cron_stub$;
    CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;
  `);

  const pairingSchema = readFileSync(
    path.join(repoRoot, 'supabase/migrations/202607160001_device_pairing.sql'),
    'utf8',
  );
  const cronExtension =
    /create extension if not exists pg_cron with schema extensions\s*;/i;
  assert.equal((pairingSchema.match(cronExtension) ?? []).length, 1);

  for (const name of migrations) {
    let sql = readFileSync(path.join(repoRoot, 'supabase/migrations', name), 'utf8');
    sql = sql.replace(
      /create extension if not exists pgcrypto with schema extensions\s*;/gi,
      '-- Test harness: pgcrypto is installed in the local extensions schema.',
    );
    sql = sql.replace(
      cronExtension,
      '-- Test harness: pg_cron is not installed; cron.schedule is stubbed locally.',
    );
    await client.query(sql);
  }
}

export async function ensureLocalSchema(client, repoRoot) {
  await client.query(`CREATE SCHEMA IF NOT EXISTS test_support;
    CREATE TABLE IF NOT EXISTS test_support.applied_migrations (
      name text PRIMARY KEY,
      applied_at timestamptz NOT NULL DEFAULT now()
    );`);
  const { rows } = await client.query(
    'SELECT name FROM test_support.applied_migrations ORDER BY name',
  );
  const applied = new Set(rows.map((row) => row.name));
  if (migrations.every((name) => applied.has(name))) return false;
  if (applied.size !== 0) {
    throw new Error('Local QA database has a partial migration marker; preserve it and inspect manually.');
  }

  await applyLocalMigrations(client, repoRoot);
  await client.query(
    'INSERT INTO test_support.applied_migrations (name) SELECT unnest($1::text[])',
    [migrations],
  );
  return true;
}

export const localMigrationNames = Object.freeze([...migrations]);
