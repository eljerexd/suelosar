import { createHmac, randomBytes, randomUUID, createHash } from 'node:crypto';
import { createRequire } from 'node:module';
import { existsSync } from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { ensureLocalSchema } from './database.mjs';

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const harnessRoot = path.resolve(
  process.env.SUELOSAR_PG_HARNESS_ROOT ??
    'D:/SuelosAR_PostgresPairing_QA_20261126_01',
);
const embeddedModule = path.join(harnessRoot, 'node_modules/embedded-postgres/dist/index.js');
if (!existsSync(embeddedModule)) {
  throw new Error(`Missing isolated PostgreSQL dependencies in ${harnessRoot}`);
}

const requireFromHarness = createRequire(path.join(harnessRoot, 'runner.cjs'));
const { Client, Pool } = requireFromHarness('pg');
const { default: EmbeddedPostgres } = await import(pathToFileURL(embeddedModule).href);

const postgresPort = 55500;
const httpPort = 55501;
const database = process.env.SUELOSAR_SYNCQA_DATABASE ?? 'suelosar_syncqa';
if (!/^[a-z][a-z0-9_]{0,62}$/.test(database)) {
  throw new Error('Invalid local QA database name');
}
const databaseDir = path.join(harnessRoot, 'pgdata');
const postgresPassword = 'SuelosAR_Local_Only_Not_A_Secret_2026';
const apiKey = 'local-syncqa-public-key-v1';
const jwtSecret = 'Local-only SuelosAR sync QA JWT secret; never use outside this harness.';
const accessTokenSeconds = 3600;
const tableNames = new Set(['markers', 'measurements', 'favorites']);
const selectedColumns = new Set([
  'uuid', 'device_uuid', 'created_at', 'updated_at', 'deleted_at',
  'sync_state', 'payload',
]);

const rpcDefinitions = {
  register_sync_device: [
    ['p_device_uuid', 'uuid'], ['p_device_name', 'text'], ['p_platform', 'text'],
  ],
  create_pairing_session: [['p_device_uuid', 'uuid']],
  claim_pairing_session: [
    ['p_device_uuid', 'uuid'], ['p_device_name', 'text'], ['p_platform', 'text'],
    ['p_token', 'text'], ['p_pairing_code', 'text'],
  ],
  list_paired_devices: [['p_device_uuid', 'uuid']],
  rename_paired_device: [
    ['p_current_device_uuid', 'uuid'], ['p_target_device_uuid', 'uuid'],
    ['p_device_name', 'text'],
  ],
  remove_paired_device: [
    ['p_current_device_uuid', 'uuid'], ['p_target_device_uuid', 'uuid'],
  ],
};

const postgres = new EmbeddedPostgres({
  databaseDir,
  user: 'postgres',
  password: postgresPassword,
  port: postgresPort,
  persistent: true,
  createPostgresUser: false,
  autoRehydrateSymlinks: true,
  postgresFlags: ['-h', '127.0.0.1'],
  onLog: (message) => console.log(`[postgres] ${message}`),
  onError: (error) => console.error(`[postgres-error] ${error.name}`),
});

let postgresStarted = false;
let admin;
let pool;
let httpServer;
let requestGracefulStop;
const gracefulStopRequested = new Promise((resolve) => {
  requestGracefulStop = resolve;
});

function b64url(value) {
  return Buffer.from(value).toString('base64url');
}

function signJwt(payload) {
  const header = b64url(JSON.stringify({ alg: 'HS256', typ: 'JWT' }));
  const body = b64url(JSON.stringify(payload));
  const data = `${header}.${body}`;
  const signature = createHmac('sha256', jwtSecret).update(data).digest('base64url');
  return `${data}.${signature}`;
}

function verifyJwt(token) {
  const parts = token.split('.');
  if (parts.length !== 3) return null;
  const data = `${parts[0]}.${parts[1]}`;
  const expected = createHmac('sha256', jwtSecret).update(data).digest();
  const supplied = Buffer.from(parts[2], 'base64url');
  if (expected.length !== supplied.length || !expected.equals(supplied)) return null;
  try {
    const payload = JSON.parse(Buffer.from(parts[1], 'base64url').toString('utf8'));
    if (payload.role !== 'authenticated' || payload.exp <= Math.floor(Date.now() / 1000)) return null;
    return payload;
  } catch {
    return null;
  }
}

function refreshHash(token) {
  return createHash('sha256').update(token).digest('hex');
}

function issueSession(user) {
  const now = Math.floor(Date.now() / 1000);
  const refreshToken = randomBytes(48).toString('base64url');
  const accessToken = signJwt({
    aud: 'authenticated',
    role: 'authenticated',
    sub: user.id,
    iat: now,
    exp: now + accessTokenSeconds,
    iss: `http://127.0.0.1:${httpPort}/auth/v1`,
    aal: 'aal1',
    session_id: randomUUID(),
    is_anonymous: true,
    app_metadata: { provider: 'anonymous', providers: ['anonymous'] },
    user_metadata: user.raw_user_meta_data,
  });
  return {
    access_token: accessToken,
    token_type: 'bearer',
    expires_in: accessTokenSeconds,
    expires_at: now + accessTokenSeconds,
    refresh_token: refreshToken,
    user: publicUser(user),
  };
}

function publicUser(user) {
  return {
    id: user.id,
    aud: 'authenticated',
    role: 'authenticated',
    email: null,
    phone: null,
    app_metadata: { provider: 'anonymous', providers: ['anonymous'] },
    user_metadata: user.raw_user_meta_data,
    identities: [],
    created_at: user.created_at,
    updated_at: user.updated_at ?? user.created_at,
    is_anonymous: true,
  };
}

async function bodyJson(request) {
  let source = '';
  for await (const chunk of request) {
    source += chunk;
    if (source.length > 1024 * 1024) throw httpError(413, 'request body too large');
  }
  return source ? JSON.parse(source) : {};
}

function httpError(status, message, code = 'LOCAL_QA_ERROR', details = null) {
  return Object.assign(new Error(message), { status, code, details });
}

function sendJson(response, status, value, headers = {}) {
  const encoded = JSON.stringify(value);
  response.writeHead(status, {
    'content-type': 'application/json; charset=utf-8',
    'content-length': Buffer.byteLength(encoded),
    'cache-control': 'no-store',
    ...headers,
  });
  response.end(encoded);
}

function sendEmpty(response, status = 204) {
  response.writeHead(status, { 'cache-control': 'no-store' });
  response.end();
}

function assertApiKey(request) {
  if (request.headers.apikey !== apiKey) throw httpError(401, 'Invalid local QA API key', 'invalid_api_key');
}

function bearerClaims(request) {
  assertApiKey(request);
  const match = /^Bearer\s+(.+)$/i.exec(request.headers.authorization ?? '');
  const claims = match ? verifyJwt(match[1]) : null;
  if (!claims?.sub) throw httpError(401, 'Invalid or expired local QA session', 'invalid_token');
  return claims;
}

async function findUser(userId) {
  const { rows } = await pool.query(
    'SELECT id, raw_user_meta_data, created_at FROM auth.users WHERE id = $1::uuid',
    [userId],
  );
  if (!rows[0]) throw httpError(401, 'Local QA user not found', 'user_not_found');
  return rows[0];
}

async function createAuthUser(metadata) {
  const deviceUuid = metadata?.device_uuid;
  if (typeof deviceUuid !== 'string' || !/^[0-9a-f-]{36}$/i.test(deviceUuid)) {
    throw httpError(400, 'Anonymous signup requires a valid device_uuid in data', 'validation_failed');
  }
  const userId = randomUUID();
  const { rows } = await pool.query(
    `INSERT INTO auth.users (id, raw_user_meta_data)
     VALUES ($1::uuid, $2::jsonb)
     RETURNING id, raw_user_meta_data, created_at`,
    [userId, JSON.stringify({ device_uuid: deviceUuid })],
  );
  return rows[0];
}

async function saveRefreshToken(client, userId, refreshToken) {
  await client.query(
    `INSERT INTO test_support.auth_sessions (refresh_hash, user_id)
     VALUES ($1, $2::uuid)`,
    [refreshHash(refreshToken), userId],
  );
}

async function withAuthenticatedTransaction(claims, action) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    await client.query('SET LOCAL ROLE authenticated');
    await client.query("SELECT set_config('request.jwt.claim.sub', $1, true)", [claims.sub]);
    const result = await action(client);
    await client.query('COMMIT');
    return result;
  } catch (error) {
    await client.query('ROLLBACK').catch(() => {});
    throw error;
  } finally {
    client.release();
  }
}

async function authRoute(request, response, url) {
  assertApiKey(request);
  const route = url.pathname.slice('/auth/v1'.length);
  if (request.method === 'POST' && route === '/signup') {
    const body = await bodyJson(request);
    const user = await createAuthUser(body.data ?? {});
    const session = issueSession(user);
    const client = await pool.connect();
    try {
      await saveRefreshToken(client, user.id, session.refresh_token);
    } finally {
      client.release();
    }
    return sendJson(response, 200, session);
  }

  if (request.method === 'POST' && route === '/token' && url.searchParams.get('grant_type') === 'refresh_token') {
    const body = await bodyJson(request);
    if (typeof body.refresh_token !== 'string') throw httpError(400, 'refresh_token is required', 'validation_failed');
    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      const deleted = await client.query(
        `DELETE FROM test_support.auth_sessions
         WHERE refresh_hash = $1
         RETURNING user_id`,
        [refreshHash(body.refresh_token)],
      );
      if (!deleted.rows[0]) {
        await client.query('ROLLBACK');
        throw httpError(400, 'Invalid refresh token', 'refresh_token_not_found');
      }
      const user = await findUser(deleted.rows[0].user_id);
      const session = issueSession(user);
      await saveRefreshToken(client, user.id, session.refresh_token);
      await client.query('COMMIT');
      return sendJson(response, 200, session);
    } catch (error) {
      await client.query('ROLLBACK').catch(() => {});
      throw error;
    } finally {
      client.release();
    }
  }

  if (request.method === 'GET' && route === '/user') {
    const claims = bearerClaims(request);
    return sendJson(response, 200, publicUser(await findUser(claims.sub)));
  }

  if (request.method === 'POST' && route === '/logout') {
    const claims = bearerClaims(request);
    await pool.query('DELETE FROM test_support.auth_sessions WHERE user_id = $1::uuid', [claims.sub]);
    return sendEmpty(response);
  }
  throw httpError(404, 'Local QA Auth endpoint is not implemented', 'not_found');
}

async function rpcRoute(request, response, url) {
  const claims = bearerClaims(request);
  const name = decodeURIComponent(url.pathname.slice('/rest/v1/rpc/'.length));
  const signature = rpcDefinitions[name];
  if (!signature) throw httpError(404, 'RPC is not in the local QA allow-list', 'PGRST202');
  if (request.method !== 'POST') throw httpError(405, 'RPC requires POST', 'method_not_allowed');
  const params = await bodyJson(request);
  const values = signature.map(([parameter]) => params[parameter]);
  const call = `SELECT public.${name}(${signature.map(([, type], index) => `$${index + 1}::${type}`).join(', ')}) AS result`;
  const result = await withAuthenticatedTransaction(claims, async (client) => {
    const { rows } = await client.query(call, values);
    return rows.map((row) => row.result);
  });
  const isSetReturning = name === 'list_paired_devices';
  const value = isSetReturning ? result : (result[0] ?? null);
  return sendJson(response, 200, value, { 'content-range': '0-0/*' });
}

function validateSelect(url) {
  const columns = (url.searchParams.get('select') ?? '*').split(',').map((x) => x.trim());
  if (columns.length === 1 && columns[0] === '*') return [...selectedColumns];
  if (columns.some((column) => !selectedColumns.has(column))) {
    throw httpError(400, 'Unsupported select column in local QA API', 'PGRST100');
  }
  return columns;
}

function sqlProjection(columns) {
  return columns.map((column) => {
    if (column === 'created_at' || column === 'updated_at' || column === 'deleted_at') {
      return `to_char(${column} AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') AS ${column}`;
    }
    return column;
  }).join(', ');
}

function cursorFilter(url) {
  const filter = url.searchParams.get('or');
  if (!filter) return { sql: '', values: [] };
  const match = /^\(?updated_at\.gt\.([^,()]+),and\(updated_at\.eq\.([^,()]+),uuid\.gt\.([0-9a-f-]{36})\)\)?$/i.exec(filter);
  if (!match) throw httpError(400, 'Unsupported cursor expression in local QA API', 'PGRST100');
  return {
    sql: ' WHERE (updated_at > $1::timestamptz OR (updated_at = $2::timestamptz AND uuid > $3::uuid))',
    values: [match[1], match[2], match[3]],
  };
}

async function tableRoute(request, response, url) {
  const claims = bearerClaims(request);
  const table = decodeURIComponent(url.pathname.slice('/rest/v1/'.length));
  if (!tableNames.has(table)) throw httpError(404, 'Table is not in the local QA allow-list', 'PGRST205');

  if (request.method === 'GET') {
    const columns = validateSelect(url);
    const filter = cursorFilter(url);
    const limit = Math.min(Math.max(Number(url.searchParams.get('limit') ?? '100'), 1), 1000);
    const result = await withAuthenticatedTransaction(claims, async (client) => {
      const { rows } = await client.query(
        `SELECT ${sqlProjection(columns)} FROM public.${table}${filter.sql}
         ORDER BY updated_at ASC, uuid ASC LIMIT $${filter.values.length + 1}`,
        [...filter.values, limit],
      );
      return rows;
    });
    return sendJson(response, 200, result, { 'content-range': `0-${Math.max(0, result.length - 1)}/*` });
  }

  if (request.method === 'POST') {
    const rows = await bodyJson(request);
    if (!Array.isArray(rows)) throw httpError(400, 'Upsert payload must be an array', 'PGRST102');
    const result = await withAuthenticatedTransaction(claims, async (client) => {
      await client.query(
        `INSERT INTO public.${table}
          (uuid, device_uuid, created_at, updated_at, deleted_at, sync_state, payload)
         SELECT incoming.uuid, incoming.device_uuid, incoming.created_at,
                incoming.updated_at, incoming.deleted_at, incoming.sync_state,
                incoming.payload
         FROM jsonb_to_recordset($1::jsonb) AS incoming(
           uuid uuid, device_uuid uuid, created_at timestamptz,
           updated_at timestamptz, deleted_at timestamptz,
           sync_state text, payload jsonb
         )
         ON CONFLICT (uuid) DO UPDATE SET
           device_uuid = excluded.device_uuid,
           created_at = excluded.created_at,
           updated_at = excluded.updated_at,
           deleted_at = excluded.deleted_at,
           sync_state = excluded.sync_state,
           payload = excluded.payload`,
        [JSON.stringify(rows)],
      );
      return rows.length;
    });
    if ((request.headers.prefer ?? '').includes('return=minimal')) return sendEmpty(response);
    return sendJson(response, 201, [], { 'content-range': `0-${Math.max(0, result - 1)}/*` });
  }
  throw httpError(405, 'Method not implemented for local QA table', 'method_not_allowed');
}

async function health() {
  const { rows } = await pool.query(`
    SELECT
      current_setting('server_version') AS postgres_version,
      (SELECT count(*)::int FROM auth.users) AS auth_users,
      (SELECT count(*)::int FROM public.sync_groups) AS groups,
      (SELECT count(*)::int FROM public.paired_devices WHERE removed_at IS NULL) AS devices,
      (SELECT count(*)::int FROM public.markers) AS markers,
      (SELECT count(*)::int FROM public.measurements) AS measurements,
      (SELECT count(*)::int FROM public.favorites) AS favorites
  `);
  return {
    status: 'ok',
    backend: 'SuelosAR local Auth/PostgREST protocol simulator',
    hostedSupabase: false,
    postgresVersion: rows[0].postgres_version,
    database,
    counts: rows[0],
  };
}

function assertControlKey(request) {
  if (request.headers['x-syncqa-control'] !== apiKey) {
    throw httpError(401, 'Invalid local QA control key', 'invalid_control_key');
  }
}

async function controlRoute(request, response, url) {
  assertControlKey(request);
  if (request.method !== 'GET') throw httpError(405, 'Control endpoint requires GET', 'method_not_allowed');

  if (url.pathname === '/__qa/devices') {
    const { rows } = await pool.query(`
      SELECT d.device_uuid, d.device_name, d.platform, d.group_uuid,
             d.paired_at, d.last_sync_at, d.removed_at
      FROM public.paired_devices d
      ORDER BY d.paired_at, d.device_uuid
    `);
    return sendJson(response, 200, rows);
  }

  if (url.pathname === '/__qa/invitations') {
    const deviceUuid = url.searchParams.get('device_uuid');
    if (!deviceUuid || !/^[0-9a-f-]{36}$/i.test(deviceUuid)) {
      throw httpError(400, 'A valid test device_uuid is required', 'validation_failed');
    }
    const { rows } = await pool.query(`
      SELECT pairing_code, expires_at, consumed_at
      FROM public.pairing_tokens
      WHERE creator_device_uuid = $1::uuid
      ORDER BY created_at DESC LIMIT 1
    `, [deviceUuid]);
    return sendJson(response, 200, rows[0] ?? null);
  }

  if (url.pathname === '/__qa/records') {
    const { rows } = await pool.query(`
      SELECT 'markers' AS entity, uuid, device_uuid, group_uuid, updated_at, deleted_at, payload
      FROM public.markers
      UNION ALL
      SELECT 'measurements', uuid, device_uuid, group_uuid, updated_at, deleted_at, payload
      FROM public.measurements
      UNION ALL
      SELECT 'favorites', uuid, device_uuid, group_uuid, updated_at, deleted_at, payload
      FROM public.favorites
      ORDER BY entity, uuid
    `);
    return sendJson(response, 200, rows);
  }

  throw httpError(404, 'Local QA control endpoint not found', 'not_found');
}

const server = http.createServer(async (request, response) => {
  const startedAt = Date.now();
  const url = new URL(request.url ?? '/', `http://127.0.0.1:${httpPort}`);
  let status = 200;
  try {
    if (request.method === 'OPTIONS') return sendEmpty(response, 204);
    if (url.pathname.startsWith('/__qa/') && url.pathname !== '/__qa/health' && url.pathname !== '/__qa/shutdown') {
      return await controlRoute(request, response, url);
    }
    if (request.method === 'POST' && url.pathname === '/__qa/shutdown') {
      if (request.headers['x-syncqa-control'] !== apiKey) {
        throw httpError(401, 'Invalid local QA control key', 'invalid_control_key');
      }
      sendEmpty(response, 202);
      setTimeout(() => requestGracefulStop(), 25);
      return;
    }
    if (request.method === 'GET' && url.pathname === '/__qa/health') {
      return sendJson(response, 200, await health());
    }
    if (url.pathname.startsWith('/auth/v1/')) return await authRoute(request, response, url);
    if (url.pathname.startsWith('/rest/v1/rpc/')) return await rpcRoute(request, response, url);
    if (url.pathname.startsWith('/rest/v1/')) return await tableRoute(request, response, url);
    throw httpError(404, 'Endpoint is not implemented by local QA simulator', 'not_found');
  } catch (error) {
    status = error.status ?? 400;
    const body = {
      code: error.code ?? 'LOCAL_QA_ERROR',
      message: error.message,
      details: error.details ?? null,
      hint: null,
    };
    sendJson(response, status, body);
  } finally {
    console.log(`[http] ${request.method} ${url.pathname} ${status} ${Date.now() - startedAt}ms`);
  }
});

async function gracefulStop() {
  if (httpServer?.listening) {
    await new Promise((resolve) => httpServer.close(resolve));
  }
  await pool?.end();
  await admin?.end();
  if (postgresStarted && postgres.process) {
    const serverProcess = postgres.process;
    const exited = new Promise((resolve, reject) => {
      serverProcess.once('exit', resolve);
      serverProcess.once('error', reject);
    });
    const pgCtl = path.join(
      harnessRoot,
      'node_modules/@embedded-postgres/windows-x64/native/bin/pg_ctl.exe',
    );
    const stopped = spawn(pgCtl, [
      'stop', '-D', databaseDir, '-m', 'fast', '-w', '-t', '30',
    ], { windowsHide: true });
    let stopOutput = '';
    stopped.stdout?.on('data', (chunk) => { stopOutput += chunk.toString(); });
    stopped.stderr?.on('data', (chunk) => { stopOutput += chunk.toString(); });
    const stopResult = await new Promise((resolve, reject) => {
      stopped.once('error', reject);
      stopped.once('close', (code) => resolve(code));
    });
    if (stopResult !== 0) {
      throw new Error(`Could not stop isolated PostgreSQL cleanly: ${stopOutput.trim() || stopResult}`);
    }
    await exited;
    postgres.process = undefined;
    await postgres.stop();
  }
}

try {
  if (!existsSync(path.join(databaseDir, 'PG_VERSION'))) await postgres.initialise();
  await postgres.start();
  postgresStarted = true;
  admin = postgres.getPgClient('postgres', '127.0.0.1');
  await admin.connect();
  const dbExists = await admin.query('SELECT 1 FROM pg_database WHERE datname = $1', [database]);
  if (!dbExists.rowCount) await admin.query(`CREATE DATABASE ${database}`);
  pool = new Pool({
    host: '127.0.0.1',
    port: postgresPort,
    database,
    user: 'postgres',
    password: postgresPassword,
    max: 12,
    connectionTimeoutMillis: 5000,
  });
  const setupClient = await pool.connect();
  try {
    const newlyMigrated = await ensureLocalSchema(setupClient, repoRoot);
    await setupClient.query(`
      ALTER TABLE auth.users
        ADD COLUMN IF NOT EXISTS created_at timestamptz NOT NULL DEFAULT now(),
        ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();
      CREATE TABLE IF NOT EXISTS test_support.auth_sessions (
        refresh_hash text PRIMARY KEY,
        user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
        created_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE INDEX IF NOT EXISTS auth_sessions_user_idx
        ON test_support.auth_sessions(user_id);
    `);
    if (newlyMigrated) console.log('[database] four local migrations applied');
  } finally {
    setupClient.release();
  }

  const localHealth = await health();
  if (localHealth.postgresVersion !== '15.20') {
    console.warn(`[database] QA was run previously on PostgreSQL ${localHealth.postgresVersion}`);
  }
  httpServer = server.listen(httpPort, '127.0.0.1', () => {
    console.log(`Local QA API listening on 127.0.0.1:${httpPort}`);
    console.log(`PostgreSQL is loopback-only at 127.0.0.1:${postgresPort}`);
    console.log(`Database ${database}; isolated simulator, hosted Supabase=false`);
  });
  await gracefulStopRequested;
} finally {
  await gracefulStop();
}
