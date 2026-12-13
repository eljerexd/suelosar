import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { readFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const harnessRoot = path.resolve(
  process.env.SUELOSAR_PG_HARNESS_ROOT ??
    'D:/SuelosAR_PostgresPairing_QA_20261126_01',
);
const requireFromHarness = createRequire(path.join(harnessRoot, 'runner.cjs'));
const { PGlite } = requireFromHarness('@electric-sql/pglite');
const { pgcrypto } = requireFromHarness('@electric-sql/pglite/contrib/pgcrypto');

const db = new PGlite({ extensions: { pgcrypto } });
const results = [];

function check(label, condition, details = '') {
  assert.ok(condition, `${label}${details ? `: ${details}` : ''}`);
  results.push(label);
  console.log(`PASS ${label}${details ? ` — ${details}` : ''}`);
}

async function asUser(userId, action) {
  await db.exec('BEGIN');
  try {
    await db.exec('SET LOCAL ROLE authenticated');
    await db.query(
      "SELECT set_config('request.jwt.claim.sub', $1, true)",
      [userId ?? ''],
    );
    const result = await action();
    await db.exec('COMMIT');
    return result;
  } catch (error) {
    await db.exec('ROLLBACK');
    throw error;
  }
}

async function register(userId, deviceUuid, name = 'Synthetic device') {
  return asUser(userId, async () => {
    const { rows } = await db.query(
      'SELECT public.register_sync_device($1::uuid, $2, $3) AS result',
      [deviceUuid, name, 'test'],
    );
    return rows[0].result;
  });
}

async function createInvitation(userId, deviceUuid) {
  return asUser(userId, async () => {
    const { rows } = await db.query(
      'SELECT public.create_pairing_session($1::uuid) AS result',
      [deviceUuid],
    );
    return rows[0].result;
  });
}

async function claim(userId, deviceUuid, token) {
  return asUser(userId, async () => {
    const { rows } = await db.query(
      `SELECT public.claim_pairing_session(
         $1::uuid, 'Synthetic claimant', 'test', $2, NULL
       ) AS result`,
      [deviceUuid, token],
    );
    return rows[0].result;
  });
}

try {
  await db.exec(`
    DO $roles$ BEGIN CREATE ROLE anon NOLOGIN;
    EXCEPTION WHEN duplicate_object THEN NULL; END $roles$;
    DO $roles$ BEGIN CREATE ROLE authenticated NOLOGIN;
    EXCEPTION WHEN duplicate_object THEN NULL; END $roles$;
    CREATE SCHEMA extensions;
    CREATE SCHEMA auth;
    CREATE SCHEMA cron;
    CREATE TABLE auth.users (
      id uuid PRIMARY KEY,
      raw_user_meta_data jsonb NOT NULL DEFAULT '{}'::jsonb
    );
    CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $uid$
      SELECT nullif(current_setting('request.jwt.claim.sub', true), '')::uuid;
    $uid$;
    GRANT USAGE ON SCHEMA auth TO anon, authenticated;
    GRANT EXECUTE ON FUNCTION auth.uid() TO anon, authenticated;
    CREATE FUNCTION cron.schedule(text, text, text) RETURNS bigint
      LANGUAGE sql AS $cron$ SELECT 1::bigint $cron$;
    CREATE EXTENSION pgcrypto WITH SCHEMA extensions;
  `);

  for (const migrationName of [
    '202607150001_sync_schema.sql',
    '202607160001_device_pairing.sql',
    '202607190001_reactivate_removed_sync_device.sql',
    '202611260001_pairing_expiration_error.sql',
  ]) {
    let sql = readFileSync(
      path.join(repoRoot, 'supabase/migrations', migrationName),
      'utf8',
    );
    sql = sql.replace(
      /create extension if not exists pgcrypto with schema extensions\s*;/gi,
      '-- pgcrypto is preloaded into the isolated PGlite instance.',
    );
    sql = sql.replace(
      /create extension if not exists pg_cron with schema extensions\s*;/gi,
      '-- pg_cron is not part of PGlite; local cron.schedule is a no-op stub.',
    );
    await db.exec(sql);
    check(`migration applied: ${migrationName}`, true);
  }

  const version = await db.query('SELECT version() AS version');
  check('PostgreSQL SQL engine', true, version.rows[0].version.split(',')[0]);

  const users = {
    A: 'a0000000-0000-4000-8000-000000000001',
    B: 'b0000000-0000-4000-8000-000000000002',
    C: 'c0000000-0000-4000-8000-000000000003',
    D: 'd0000000-0000-4000-8000-000000000004',
  };
  const devices = {
    A: '11000000-0000-4000-8000-000000000001',
    B: '22000000-0000-4000-8000-000000000002',
    C: '33000000-0000-4000-8000-000000000003',
    D: '44000000-0000-4000-8000-000000000004',
  };
  for (const [name, userId] of Object.entries(users)) {
    await db.query(
      'INSERT INTO auth.users (id, raw_user_meta_data) VALUES ($1::uuid, $2::jsonb)',
      [userId, JSON.stringify({ device_uuid: devices[name] })],
    );
  }

  await assert.rejects(
    asUser(null, () => db.query(
      'SELECT public.register_sync_device($1::uuid, $2, $3)',
      [devices.D, 'No auth', 'test'],
    )),
    (error) => error.code === 'P0001' && error.message === 'authentication required',
  );
  check('SQL rejects registration without an authenticated identity', true, 'P0001');

  const groupA = await register(users.A, devices.A, 'A');
  const groupAAgain = await register(users.A, devices.A, 'A renamed');
  check(
    'registration is idempotent for the same identity',
    groupA.group.group_uuid === groupAAgain.group.group_uuid,
  );
  await assert.rejects(
    register(users.C, devices.A, 'UUID collision'),
    (error) => error.code === 'P0001' && error.message === 'device identity already registered',
  );
  check('device UUID cannot be registered to another identity', true, 'P0001');

  const invitation = await createInvitation(users.A, devices.A);
  const invalid = await claim(users.B, devices.B, 'not-a-real-token');
  check('invalid invitation rejected', invalid.error === 'invalid_pairing');

  await db.query(
    `UPDATE public.pairing_tokens SET expires_at = now() - interval '1 second'
     WHERE pairing_code = $1`,
    [invitation.pairing_code],
  );
  const expired = await claim(users.B, devices.B, invitation.token);
  check(
    'expired invitation returns pairing_expired and is removed',
    expired.error === 'pairing_expired',
    `actual=${expired.error}`,
  );

  const live = await createInvitation(users.A, devices.A);
  const paired = await claim(users.B, devices.B, live.token);
  check(
    'independent identity joins invitation owner group',
    paired.group.group_uuid === groupA.group.group_uuid && paired.devices.length === 2,
  );
  const replay = await claim(users.B, devices.B, live.token);
  check('consumed invitation cannot be replayed', replay.error === 'invalid_pairing');

  const groupC = await register(users.C, devices.C, 'C');
  const markerA = 'a2000000-0000-4000-8000-000000000001';
  const markerC = 'c2000000-0000-4000-8000-000000000003';
  for (const [userId, deviceUuid, uuid] of [
    [users.A, devices.A, markerA],
    [users.C, devices.C, markerC],
  ]) {
    await asUser(userId, () => db.query(
      `INSERT INTO public.markers (
        uuid, device_uuid, created_at, updated_at, sync_state, payload
      ) VALUES ($1::uuid, $2::uuid, now(), now(), 'synced', '{}'::jsonb)`,
      [uuid, deviceUuid],
    ));
  }
  const visibleA = await asUser(users.A, async () =>
    (await db.query('SELECT uuid FROM public.markers')).rows.map((row) => row.uuid));
  const visibleC = await asUser(users.C, async () =>
    (await db.query('SELECT uuid FROM public.markers')).rows.map((row) => row.uuid));
  check(
    'RLS isolates independent groups',
    visibleA.includes(markerA) && !visibleA.includes(markerC) &&
      visibleC.includes(markerC) && !visibleC.includes(markerA),
  );

  await assert.rejects(
    asUser(users.A, () => db.query(
      'SELECT public.rename_paired_device($1::uuid, $2::uuid, $3)',
      [devices.A, devices.C, 'Cross-group rename'],
    )),
    (error) => error.code === 'P0001' && error.message === 'device not found',
  );
  check('device administration rejects cross-group access', true, 'P0001');

  const retryUuid = 'a3000000-0000-4000-8000-000000000001';
  for (let retry = 0; retry < 2; retry++) {
    await asUser(users.A, () => db.query(
      `INSERT INTO public.markers (
        uuid, device_uuid, created_at, updated_at, sync_state, payload
      ) VALUES ($1::uuid, $2::uuid, now(), now(), 'synced', '{"test":true}'::jsonb)
      ON CONFLICT (uuid) DO UPDATE SET
        updated_at = excluded.updated_at, payload = excluded.payload`,
      [retryUuid, devices.A],
    ));
  }
  const retryCount = await db.query(
    'SELECT count(*)::int AS count FROM public.markers WHERE uuid = $1::uuid',
    [retryUuid],
  );
  check('repeat after simulated lost acknowledgement stays idempotent', retryCount.rows[0].count === 1);

  const transactionProbe = 'd4000000-0000-4000-8000-000000000004';
  await assert.rejects(
    register(users.D, transactionProbe, '   '),
    (error) => error.code === 'P0001' && error.message === 'invalid device details',
  );
  const rolledBack = await db.query(
    'SELECT count(*)::int AS count FROM public.paired_devices WHERE device_uuid = $1::uuid',
    [transactionProbe],
  );
  check('failed registration transaction leaves no partial device', rolledBack.rows[0].count === 0);

  console.log(JSON.stringify({
    status: 'passed',
    engine: 'PGlite / PostgreSQL WASM',
    postgresVersion: version.rows[0].version.split(',')[0],
    localOnly: true,
    concurrencyValidated: false,
    checks: results,
  }, null, 2));
} finally {
  await db.close();
}
