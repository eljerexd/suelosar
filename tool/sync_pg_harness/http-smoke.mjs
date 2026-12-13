import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';

const apiUrl = process.env.SUELOSAR_SYNCQA_URL ?? 'http://127.0.0.1:55501';
const apiKey = process.env.SUELOSAR_SYNCQA_API_KEY ?? 'local-syncqa-public-key-v1';
const checks = [];

function check(name, condition) {
  assert.ok(condition, name);
  checks.push(name);
  console.log(`PASS ${name}`);
}

async function request(path, { token, method = 'GET', body, key = apiKey, headers = {} } = {}) {
  const response = await fetch(new URL(path, apiUrl), {
    method,
    headers: {
      apikey: key,
      ...(token ? { authorization: `Bearer ${token}` } : {}),
      ...(body !== undefined ? { 'content-type': 'application/json' } : {}),
      ...headers,
    },
    ...(body !== undefined ? { body: JSON.stringify(body) } : {}),
  });
  const text = await response.text();
  let json = null;
  if (text) json = JSON.parse(text);
  return { response, json };
}

async function signup(deviceUuid) {
  const { response, json } = await request('/auth/v1/signup', {
    method: 'POST',
    body: { data: { device_uuid: deviceUuid } },
  });
  assert.equal(response.status, 200, JSON.stringify(json));
  assert.ok(json.access_token && json.refresh_token && json.user.id);
  return json;
}

async function rpc(token, name, params) {
  const { response, json } = await request(`/rest/v1/rpc/${name}`, {
    token,
    method: 'POST',
    body: params,
  });
  assert.equal(response.status, 200, `${name}: ${JSON.stringify(json)}`);
  return json;
}

const health = await request('/__qa/health');
check(
  'health identifies an isolated simulator and native PostgreSQL',
  health.json?.hostedSupabase === false &&
    health.json?.backend.includes('protocol simulator') &&
    health.json?.postgresVersion.startsWith('15.'),
);

const deviceA = randomUUID();
const deviceB = randomUUID();
const outsiderDevice = randomUUID();
const userA = await signup(deviceA);
const userB = await signup(deviceB);
const outsider = await signup(outsiderDevice);
check('anonymous GoTrue-compatible signup creates distinct identities',
  userA.user.id !== userB.user.id && userA.user.id !== outsider.user.id);

const groupA = await rpc(userA.access_token, 'register_sync_device', {
  p_device_uuid: deviceA,
  p_device_name: 'Local QA A',
  p_platform: 'Android QA',
});
const groupB = await rpc(userB.access_token, 'register_sync_device', {
  p_device_uuid: deviceB,
  p_device_name: 'Local QA B',
  p_platform: 'Android QA',
});
check('independent device registrations start in separate groups',
  groupA.group.group_uuid !== groupB.group.group_uuid);

const invitation = await rpc(userA.access_token, 'create_pairing_session', {
  p_device_uuid: deviceA,
});
const paired = await rpc(userB.access_token, 'claim_pairing_session', {
  p_device_uuid: deviceB,
  p_device_name: 'Local QA B',
  p_platform: 'Android QA',
  p_token: null,
  p_pairing_code: invitation.pairing_code,
});
check('device B claims invitation through the six-digit code RPC',
  paired.group.group_uuid === groupA.group.group_uuid && paired.devices.length === 2);

const markerUuid = randomUUID();
const now = new Date().toISOString();
const marker = {
  uuid: markerUuid,
  device_uuid: deviceA,
  created_at: now,
  updated_at: now,
  deleted_at: null,
  sync_state: 'synced',
  payload: { name: 'Native PostgreSQL QA marker', latitude: -34.6, longitude: -58.4 },
};
const uploaded = await request('/rest/v1/markers?on_conflict=uuid', {
  token: userA.access_token,
  method: 'POST',
  body: [marker],
  headers: { prefer: 'resolution=merge-duplicates,return=minimal' },
});
check('PostgREST-compatible upsert accepts A marker into native PostgreSQL',
  uploaded.response.status === 204);

const query = new URLSearchParams({
  select: 'uuid,device_uuid,created_at,updated_at,deleted_at,sync_state,payload',
  order: 'updated_at.asc,uuid.asc',
  limit: '50',
});
const { response: downloadResponse, json: downloaded } = await request(
  `/rest/v1/markers?${query}`,
  { token: userB.access_token },
);
check('paired B reads A marker through group RLS',
  downloadResponse.status === 200 && downloaded.some((row) => row.uuid === markerUuid));

const { json: outsiderRows } = await request(`/rest/v1/markers?${query}`, {
  token: outsider.access_token,
});
check('unpaired outsider cannot see group marker under RLS',
  Array.isArray(outsiderRows) && !outsiderRows.some((row) => row.uuid === markerUuid));

const retry = await request('/rest/v1/markers?on_conflict=uuid', {
  token: userA.access_token,
  method: 'POST',
  body: [marker],
  headers: { prefer: 'resolution=merge-duplicates,return=minimal' },
});
const { json: afterRetry } = await request(`/rest/v1/markers?${query}`, {
  token: userB.access_token,
});
check('repeat upsert after lost-response simulation remains one UUID',
  retry.response.status === 204 && afterRetry.filter((row) => row.uuid === markerUuid).length === 1);

const refreshed = await request('/auth/v1/token?grant_type=refresh_token', {
  method: 'POST',
  body: { refresh_token: userA.refresh_token },
});
check('refresh token rotates against a persistent local auth session',
  refreshed.response.status === 200 && refreshed.json.user.id === userA.user.id);
const currentUser = await request('/auth/v1/user', { token: refreshed.json.access_token });
check('refreshed access token resolves its independent user',
  currentUser.response.status === 200 && currentUser.json.id === userA.user.id);

const rejected = await request(`/rest/v1/markers?${query}`, {
  token: userA.access_token,
  key: 'not-the-local-test-key',
});
check('gateway rejects a non-test API key', rejected.response.status === 401);

console.log(JSON.stringify({
  status: 'passed',
  backend: 'local protocol simulator',
  postgres: health.json.postgresVersion,
  hostedSupabase: false,
  checks,
}, null, 2));
