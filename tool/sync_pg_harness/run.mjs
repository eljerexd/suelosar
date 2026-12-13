import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { createRequire } from 'node:module';
import { existsSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { applyLocalMigrations } from './database.mjs';

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const harnessRoot = path.resolve(
  process.env.SUELOSAR_PG_HARNESS_ROOT ??
    'D:/SuelosAR_PostgresPairing_QA_20261126_01',
);
const embeddedModule = path.join(
  harnessRoot,
  'node_modules/embedded-postgres/dist/index.js',
);
const requireFromHarness = createRequire(path.join(harnessRoot, 'runner.cjs'));
const { Client } = requireFromHarness('pg');
const { default: EmbeddedPostgres } = await import(
  pathToFileURL(embeddedModule).href
);

if (!existsSync(embeddedModule)) {
  throw new Error(`Missing isolated PostgreSQL dependencies in ${harnessRoot}`);
}

// 55439 is reserved by a Windows excluded-port range on the test host.
// Keep the server loopback-only on this confirmed available local port.
const port = 55500;
const dataDir = path.join(harnessRoot, 'pgdata');
const password = 'SuelosAR_Local_Only_Not_A_Secret_2026';
const runId = new Date().toISOString().replace(/[-:.TZ]/g, '').slice(0, 14);
const database = `pairing_test_${runId}`;
const identities = {
  A: 'a0000000-0000-4000-8000-000000000001',
  B: 'b0000000-0000-4000-8000-000000000002',
  C: 'c0000000-0000-4000-8000-000000000003',
  D: 'd0000000-0000-4000-8000-000000000004',
  E: 'e0000000-0000-4000-8000-000000000005',
  F: 'f0000000-0000-4000-8000-000000000006',
  G: 'a1000000-0000-4000-8000-000000000007',
};
const devices = {
  A: '11000000-0000-4000-8000-000000000001',
  B: '22000000-0000-4000-8000-000000000002',
  C: '33000000-0000-4000-8000-000000000003',
  D: '44000000-0000-4000-8000-000000000004',
  E: '55000000-0000-4000-8000-000000000005',
  F: '66000000-0000-4000-8000-000000000006',
  G: '77000000-0000-4000-8000-000000000007',
};

const postgres = new EmbeddedPostgres({
  databaseDir: dataDir,
  user: 'postgres',
  password,
  port,
  persistent: true,
  createPostgresUser: false,
  autoRehydrateSymlinks: true,
  postgresFlags: ['-h', '127.0.0.1'],
  onLog: (message) => console.log(`[postgres] ${message}`),
  onError: (error) => console.error('[postgres-error]', safeError(error)),
});

let admin;
const clients = [];
let started = false;
const results = [];

function check(label, condition, details = '') {
  assert.ok(condition, `${label}${details ? `: ${details}` : ''}`);
  results.push(label);
  console.log(`PASS ${label}${details ? ` — ${details}` : ''}`);
}

function safeError(error) {
  return error instanceof Error ? `${error.name}: ${error.message}` : String(error);
}

async function asUser(client, userId, action) {
  await client.query('BEGIN');
  try {
    await client.query('SET LOCAL ROLE authenticated');
    await client.query(
      "SELECT set_config('request.jwt.claim.sub', $1, true)",
      [userId ?? ''],
    );
    const value = await action();
    await client.query('COMMIT');
    return value;
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  }
}

async function register(client, userId, deviceUuid, name = 'Synthetic device') {
  return asUser(client, userId, async () => {
    const { rows } = await client.query(
      'SELECT public.register_sync_device($1::uuid, $2, $3) AS result',
      [deviceUuid, name, 'test'],
    );
    return rows[0].result;
  });
}

async function createInvitation(client, userId, deviceUuid) {
  return asUser(client, userId, async () => {
    const { rows } = await client.query(
      'SELECT public.create_pairing_session($1::uuid) AS result',
      [deviceUuid],
    );
    return rows[0].result;
  });
}

async function claim(client, userId, deviceUuid, token, pairingCode = null) {
  return asUser(client, userId, async () => {
    const { rows } = await client.query(
      `SELECT public.claim_pairing_session(
         $1::uuid, 'Synthetic claimant', 'test', $2, $3
       ) AS result`,
      [deviceUuid, token, pairingCode],
    );
    return rows[0].result;
  });
}

async function connectClient() {
  const client = new Client({
    host: '127.0.0.1',
    port,
    database,
    user: 'postgres',
    password,
    connectionTimeoutMillis: 5000,
  });
  await client.connect();
  clients.push(client);
  return client;
}

async function stopPostgresGracefully() {
  if (!started || !postgres.process) return;

  const serverProcess = postgres.process;
  const exited = new Promise((resolve) => serverProcess.once('exit', resolve));
  const pgCtl = path.join(
    harnessRoot,
    'node_modules/@embedded-postgres/windows-x64/native/bin/pg_ctl.exe',
  );
  const result = spawnSync(
    pgCtl,
    ['stop', '-D', dataDir, '-m', 'fast', '-w', '-t', '30'],
    { encoding: 'utf8', windowsHide: true },
  );
  if (result.status !== 0) {
    throw new Error(
      `pg_ctl could not stop isolated PostgreSQL cleanly: ${
        result.stderr?.trim() || result.error?.message || result.status
      }`,
    );
  }

  let timeout;
  try {
    await Promise.race([
      exited,
      new Promise((_, reject) => {
        timeout = setTimeout(() => reject(new Error('PostgreSQL did not exit after pg_ctl stop.')), 35000);
      }),
    ]);
  } finally {
    clearTimeout(timeout);
  }

  // embedded-postgres uses taskkill /F on Windows; after pg_ctl has shut down
  // cleanly, clear its child handle so its stop() cannot force-kill the server.
  postgres.process = undefined;
  await postgres.stop();
  started = false;
}

try {
  if (!existsSync(path.join(dataDir, 'PG_VERSION'))) {
    console.log(`Initializing isolated PostgreSQL data at ${dataDir}`);
    await postgres.initialise();
  }
  await postgres.start();
  started = true;
  admin = postgres.getPgClient('postgres', '127.0.0.1');
  await admin.connect();
  await admin.query(`CREATE DATABASE ${database}`);
  console.log(`Local PostgreSQL ready: 127.0.0.1:${port}/${database}`);

  const migrationClient = await connectClient();
  await applyLocalMigrations(migrationClient, repoRoot);
  const version = await migrationClient.query('SHOW server_version');
  check('real PostgreSQL runtime', true, version.rows[0].server_version);
  check('local Supabase auth shim', true, 'synthetic auth.uid; no hosted auth');
  check('local scheduler shim', true, 'pg_cron extension skipped; RPC SQL retained');

  for (const [name, userId] of Object.entries(identities)) {
    await migrationClient.query(
      'INSERT INTO auth.users (id, raw_user_meta_data) VALUES ($1::uuid, $2::jsonb)',
      [userId, JSON.stringify({ device_uuid: devices[name] })],
    );
    check(`synthetic auth identity ${name}`, true, userId);
  }

  const clientA = await connectClient();
  const clientB = await connectClient();
  const clientC = await connectClient();
  const clientD = await connectClient();
  const clientE = await connectClient();
  const clientF = await connectClient();
  const clientG = await connectClient();

  let registrationA = await register(clientA, identities.A, devices.A, 'A');
  const registrationAAgain = await register(
    clientA,
    identities.A,
    devices.A,
    'A renamed by client',
  );
  check(
    'registration is idempotent for the same identity',
    registrationA.group.group_uuid === registrationAAgain.group.group_uuid,
    registrationA.group.group_uuid,
  );
  registrationA = registrationAAgain;

  await assert.rejects(
    asUser(clientG, null, async () =>
      clientG.query(
        'SELECT public.register_sync_device($1::uuid, $2, $3)',
        [devices.G, 'Unauthenticated', 'test'],
      ),
    ),
    (error) => error.code === 'P0001' && error.message === 'authentication required',
  );
  check('unauthenticated registration rejected by SQL', true, 'P0001');

  await assert.rejects(
    register(clientC, identities.C, devices.A, 'UUID collision'),
    (error) =>
      error.code === 'P0001' &&
      error.message === 'device identity already registered',
  );
  check('device UUID cannot be registered to a second auth identity', true, 'P0001');

  const invitationA = await createInvitation(clientA, identities.A, devices.A);
  assert.match(invitationA.pairing_code, /^\d{6}$/);
  check('pairing session contract', true, `expires ${invitationA.expires_at}`);

  const invalid = await claim(clientB, identities.B, devices.B, 'invalid-test-token');
  check('invalid invitation rejected by SQL', invalid.error === 'invalid_pairing');

  await migrationClient.query(
    `UPDATE public.pairing_tokens SET expires_at = now() - interval '1 second'
     WHERE pairing_code = $1`,
    [invitationA.pairing_code],
  );
  const expired = await claim(clientB, identities.B, devices.B, invitationA.token);
  check(
    'expired invitation returns the specific SQL error',
    expired.error === 'pairing_expired',
    `actual=${expired.error}`,
  );
  const codeInvitation = await createInvitation(clientA, identities.A, devices.A);
  await migrationClient.query(
    `UPDATE public.pairing_tokens SET expires_at = now() - interval '1 second'
     WHERE pairing_code = $1`,
    [codeInvitation.pairing_code],
  );
  const expiredByCode = await claim(
    clientB,
    identities.B,
    devices.B,
    null,
    codeInvitation.pairing_code,
  );
  check(
    'expired invitation is rejected through the six-digit code path',
    expiredByCode.error === 'pairing_expired',
    `actual=${expiredByCode.error}`,
  );

  const liveInvitation = await createInvitation(clientA, identities.A, devices.A);
  const claimed = await claim(clientB, identities.B, devices.B, liveInvitation.token);
  check(
    'valid invitation joins the existing group',
    claimed.group?.group_uuid === registrationA.group.group_uuid,
  );
  const replay = await claim(clientB, identities.B, devices.B, liveInvitation.token);
  check('consumed invitation cannot be replayed', replay.error === 'invalid_pairing');

  const devicesA = await asUser(clientA, identities.A, async () => {
    const { rows } = await clientA.query(
      'SELECT * FROM public.list_paired_devices($1::uuid)',
      [devices.A],
    );
    return rows;
  });
  check(
    'paired group returns both independently authenticated devices',
    devicesA.length === 2 && new Set(devicesA.map((row) => row.device_uuid)).size === 2,
  );

  const registrationC = await register(clientC, identities.C, devices.C, 'C');
  check(
    'third device remains in an independent group',
    registrationC.group.group_uuid !== registrationA.group.group_uuid,
  );

  await assert.rejects(
    asUser(clientA, identities.A, () =>
      clientA.query(
        'SELECT public.rename_paired_device($1::uuid,$2::uuid,$3)',
        [devices.A, devices.C, 'Cross-group rename'],
      ),
    ),
    (error) => error.code === 'P0001' && error.message === 'device not found',
  );
  check('device administration cannot cross group boundary', true, 'P0001');

  const markerA = 'a2000000-0000-4000-8000-000000000001';
  const markerC = 'c2000000-0000-4000-8000-000000000003';
  for (const [client, userId, deviceUuid, markerUuid, label] of [
    [clientA, identities.A, devices.A, markerA, 'A marker'],
    [clientC, identities.C, devices.C, markerC, 'C marker'],
  ]) {
    await asUser(client, userId, () =>
      client.query(
        `INSERT INTO public.markers (
           uuid, device_uuid, created_at, updated_at, sync_state, payload
         ) VALUES ($1::uuid, $2::uuid, now(), now(), 'synced', $3::jsonb)`,
        [markerUuid, deviceUuid, JSON.stringify({ name: label })],
      ),
    );
  }
  const visibleToA = await asUser(clientA, identities.A, async () => {
    const { rows } = await clientA.query('SELECT uuid FROM public.markers ORDER BY uuid');
    return rows.map((row) => row.uuid);
  });
  const visibleToC = await asUser(clientC, identities.C, async () => {
    const { rows } = await clientC.query('SELECT uuid FROM public.markers ORDER BY uuid');
    return rows.map((row) => row.uuid);
  });
  check(
    'RLS isolates data before pairing',
    visibleToA.includes(markerA) && !visibleToA.includes(markerC) &&
      visibleToC.includes(markerC) && !visibleToC.includes(markerA),
  );

  const retryUuid = 'a3000000-0000-4000-8000-000000000001';
  const payload = JSON.stringify({ name: 'committed once' });
  await asUser(clientA, identities.A, () =>
    clientA.query(
      `INSERT INTO public.markers (uuid, device_uuid, created_at, updated_at, sync_state, payload)
       VALUES ($1::uuid,$2::uuid,now(),now(),'synced',$3::jsonb)
       ON CONFLICT (uuid) DO UPDATE SET updated_at=EXCLUDED.updated_at, payload=EXCLUDED.payload`,
      [retryUuid, devices.A, payload],
    ),
  );
  // Simulate the client losing the acknowledgement after the committed upsert.
  const ackLost = true;
  await asUser(clientA, identities.A, () =>
    clientA.query(
      `INSERT INTO public.markers (uuid, device_uuid, created_at, updated_at, sync_state, payload)
       VALUES ($1::uuid,$2::uuid,now(),now(),'synced',$3::jsonb)
       ON CONFLICT (uuid) DO UPDATE SET updated_at=EXCLUDED.updated_at, payload=EXCLUDED.payload`,
      [retryUuid, devices.A, payload],
    ),
  );
  const upsertCount = await migrationClient.query(
    'SELECT count(*)::int AS count FROM public.markers WHERE uuid=$1::uuid',
    [retryUuid],
  );
  check('lost-ack retry remains idempotent', ackLost && upsertCount.rows[0].count === 1);

  const inviteClients = await Promise.all(
    Array.from({ length: 8 }, () => connectClient()),
  );
  const parallelInvitations = await Promise.all(
    inviteClients.map((client, index) =>
      createInvitation(
        client,
        index % 2 === 0 ? identities.A : identities.B,
        index % 2 === 0 ? devices.A : devices.B,
      ),
    ),
  );
  check(
    'parallel invitation creation returns unique one-use token/code pairs',
    new Set(parallelInvitations.map((item) => item.pairing_code)).size === 8 &&
      new Set(parallelInvitations.map((item) => item.token)).size === 8,
    '8 simultaneous creators',
  );

  const concurrentOwner = await register(clientD, identities.D, devices.D, 'D');
  await register(clientE, identities.E, devices.E, 'E');
  await register(clientF, identities.F, devices.F, 'F');
  await migrationClient.query(`
    CREATE SCHEMA IF NOT EXISTS test_support;
    CREATE OR REPLACE FUNCTION test_support.pause_pairing_consume()
    RETURNS trigger LANGUAGE plpgsql AS $pause$
    BEGIN
      IF OLD.consumed_at IS NULL AND NEW.consumed_at IS NOT NULL THEN
        PERFORM pg_sleep(0.35);
      END IF;
      RETURN NEW;
    END;
    $pause$;
    DROP TRIGGER IF EXISTS test_pause_pairing_consume ON public.pairing_tokens;
    CREATE TRIGGER test_pause_pairing_consume
      BEFORE UPDATE OF consumed_at ON public.pairing_tokens
      FOR EACH ROW EXECUTE FUNCTION test_support.pause_pairing_consume();
  `);
  const createSyntheticClaimant = async () => {
    const userId = randomUUID();
    const deviceUuid = randomUUID();
    await migrationClient.query(
      'INSERT INTO auth.users (id, raw_user_meta_data) VALUES ($1::uuid, $2::jsonb)',
      [userId, JSON.stringify({ device_uuid: deviceUuid })],
    );
    return { client: await connectClient(), userId, deviceUuid };
  };

  for (let iteration = 0; iteration < 10; iteration++) {
    const invitation = await createInvitation(
      clientD,
      identities.D,
      devices.D,
    );
    const contenders = iteration === 0
      ? [
          { client: clientE, userId: identities.E, deviceUuid: devices.E },
          { client: clientF, userId: identities.F, deviceUuid: devices.F },
        ]
      : await Promise.all([createSyntheticClaimant(), createSyntheticClaimant()]);
    const race = await Promise.all(contenders.map((contender) =>
      claim(contender.client, contender.userId, contender.deviceUuid, invitation.token),
    ));
    const winners = race.filter(
      (result) => result.group?.group_uuid === concurrentOwner.group.group_uuid,
    );
    const rejected = race.filter((result) => result.error === 'invalid_pairing');
    check(
      `concurrent token claim has exactly one winner (race ${iteration + 1}/10)`,
      winners.length === 1 && rejected.length === 1,
      JSON.stringify(race.map((result) => result.error ?? 'claimed')),
    );
  }

  for (let iteration = 0; iteration < 10; iteration++) {
    const invitation = await createInvitation(
      clientD,
      identities.D,
      devices.D,
    );
    await migrationClient.query(
      `UPDATE public.pairing_tokens
       SET expires_at = now() - interval '1 second'
       WHERE pairing_code = $1`,
      [invitation.pairing_code],
    );
    const contenders = await Promise.all([
      createSyntheticClaimant(),
      createSyntheticClaimant(),
    ]);
    const race = await Promise.all(contenders.map((contender) =>
      claim(contender.client, contender.userId, contender.deviceUuid, invitation.token),
    ));
    const expiredResults = race.filter(
      (result) => result.error === 'pairing_expired',
    );
    const invalidResults = race.filter(
      (result) => result.error === 'invalid_pairing',
    );
    check(
      `concurrent expired-token claim has one expiry response (race ${iteration + 1}/10)`,
      expiredResults.length === 1 && invalidResults.length === 1,
      JSON.stringify(race.map((result) => result.error ?? 'claimed')),
    );
  }

  await register(clientG, identities.G, devices.G, 'G');
  let rateLimitResult;
  for (let attempt = 0; attempt < 9; attempt++) {
    rateLimitResult = await claim(
      clientG,
      identities.G,
      devices.G,
      `invalid-rate-limit-${attempt}`,
    );
  }
  check(
    'SQL rate limit returns too_many_attempts after the configured threshold',
    rateLimitResult.error === 'too_many_attempts',
    `actual=${rateLimitResult.error}`,
  );

  console.log(JSON.stringify({
    status: 'passed',
    postgresVersion: version.rows[0].server_version,
    database,
    localOnly: true,
    pgCron: 'scheduler omitted; cleanup SQL remains callable',
    checks: results,
  }, null, 2));
} finally {
  await Promise.allSettled(clients.map((client) => client.end()));
  if (admin) await admin.end().catch(() => {});
  await stopPostgresGracefully();
}
