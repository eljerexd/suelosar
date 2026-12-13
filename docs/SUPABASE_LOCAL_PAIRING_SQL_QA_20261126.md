# Pairing SQL QA — 2026-11-26

## Result

- The focused sync/pairing Flutter suite passed: 64 tests.
- `flutter analyze --no-pub` passed with no issues.
- The Windows listener failure was traced to port `55439` falling inside an OS-excluded TCP port range (`55354–55453`), not to PostgreSQL roles or an application permission. A one-shot bind probe confirmed `127.0.0.1:55500` was available and outside the displayed excluded ranges. No exclusions or firewall settings were changed.
- The isolated PostgreSQL 15.20 cluster started loopback-only at `127.0.0.1:55500`. The harness applied all three historical local migrations plus `202611260001_pairing_expiration_error.sql` to a fresh test database and passed 46 checks. It contacted no hosted Supabase endpoint.
- The native run verified synthetic auth identities, anonymous rejection, device UUID collision rejection, token and code invitation expiry, invalid/replayed claims, two-identity pairing, group isolation, cross-group administration rejection, transaction rollback, and lost-ack upsert idempotence.
- Eight parallel invitations returned unique one-use code/token pairs.
- Ten concurrent live-token claim races used independent PostgreSQL clients/sessions and a controlled test-only delay before token consumption; every race produced exactly one winner and one invalid/replay result.
- Ten concurrent claims against each expired token produced exactly one `pairing_expired` and one `invalid_pairing` response. No expired invitation was claimed.
- These tests validate PostgreSQL row-lock behavior for the current SQL functions on PostgreSQL 15.20, including the corrective migration.
- The native harness now stops PostgreSQL through `pg_ctl stop -m fast` and waits for a clean process exit. The latest run logged a clean database shutdown.
- The earlier PGlite 0.6.0 run remains useful for quick sequential SQL checks (15 checks), but it is not the evidence for concurrent locking. Native PostgreSQL is now that evidence.
- `Pixel_10_Pro` (`emulator-5554`, Android 17/API 37) and `Pixel_Tablet` (`emulator-5556`, Android 15/API 35) are currently booted. The Tablet was launched with the supported `-read-only -no-snapshot-save` flags; this preserves its AVD profile and is not evidence of persistent test writes. Both AVDs already contain pre-existing SuelosAR packages, which were not launched, replaced, or modified.
- `.vscode/supabase.test.env.json` is absent. The Debug app was not launched because its current embedded configuration is not verified as isolated.
- Docker CLI is installed, but its configured Docker Desktop Linux engine is not running (`dockerDesktopLinuxEngine` named pipe absent); `supabase` CLI is unavailable. No local Auth/PostgREST stack is ready. Docker was not started and no images were downloaded; only 19 GiB were free on D: during this inspection.

## SQL finding and correction

The historical `claim_pairing_session` called `cleanup_expired_pairing_tokens()` before selecting the submitted token. That cleanup deletes expired tokens, making the subsequent `pairing_expired` response unreachable for an expired token that has not already been removed. A new additive migration, `202611260001_pairing_expiration_error.sql`, removes this premature cleanup call while retaining row locking, expiry deletion/response, rate limiting, one-use token handling, and the scheduled cleanup function. The prior migration and RLS policies are unchanged.

The contract test now reads the overriding migration and checks that token lookup precedes the expiry branch and that claim does not call the destructive cleanup first. This is a source-contract regression test, **not** a substitute for executing the function in PostgreSQL.

## Isolated SQL harness

The native local runner is `tool/sync_pg_harness/run.mjs`. Its dependencies and persistent PostgreSQL data are outside the repository under:

`D:\SuelosAR_PostgresPairing_QA_20261126_01`

It applies the repository migrations to a uniquely named local database, uses synthetic `auth.uid()` identities, a local-only `pg_cron` shim, and separate PostgreSQL clients for concurrent claims. It binds only to `127.0.0.1:55500` and does not connect to Supabase hosting. The former port `55439` is in the host's excluded range and must not be reused. Do not alter Windows excluded-port ranges or substitute production credentials.

From the repository root, run:

```powershell
$env:SUELOSAR_PG_HARNESS_ROOT = 'D:\SuelosAR_PostgresPairing_QA_20261126_01'
node tool/sync_pg_harness/run.mjs
```

The successful native runner output is the runtime evidence for SQL pairing, transaction/concurrency, expiry, RLS isolation, or lost-ack behavior. Its PostgreSQL cluster and npm dependencies are test artifacts outside the repository; preserve them for subsequent work. The host's Windows excluded-port ranges are OS-managed; keep the harness loopback-only and use an available port outside those ranges rather than changing the exclusions.

For SQL execution without opening a local port, run the separate PGlite harness:

```powershell
$env:SUELOSAR_PG_HARNESS_ROOT = 'D:\SuelosAR_PostgresPairing_QA_20261126_01'
node tool/sync_pg_harness/run-pglite.mjs
```

This executes the migrations and functions inside PostgreSQL WASM with the
documented local auth and scheduler shims. It validates sequential SQL logic,
not native PostgreSQL behavior under simultaneous sessions or lock races.

## Local Auth/PostgREST protocol simulator

`tool/sync_pg_harness/serve.mjs` now exposes the subset of GoTrue/PostgREST used by the production pairing and sync adapters. It binds only to loopback (`127.0.0.1:55501`) and connects to native PostgreSQL only at `127.0.0.1:55500`. The simulator reports `hostedSupabase: false`, accepts only synthetic local auth/key material, has explicit RPC/table allowlists, and applies the repository SQL migrations and RLS. It is a compatibility simulator, not the official Supabase stack and not hosted Supabase.

An isolated device-test database can be selected without clearing the existing SQL/HTTP harness database:

```powershell
$env:SUELOSAR_PG_HARNESS_ROOT = 'D:\SuelosAR_PostgresPairing_QA_20261126_01'
$env:SUELOSAR_SYNCQA_DATABASE = 'suelosar_devices_20261127'
node tool/sync_pg_harness/serve.mjs
```

The explicit `/__qa/shutdown` control endpoint requests an orderly `pg_ctl stop -m fast`; it must be used instead of terminating the process, because `embedded-postgres` registers a Windows forced-stop hook. The endpoint is protected by the synthetic local control key. Do not reuse the local key or URLs outside this harness.

The 11-case HTTP smoke suite passed. `test/sync_pg_harness_http_test.dart` also passed using the actual production Supabase client, pairing backend and sync adapter over this local HTTP service. It exercised three synthetic identities, registration, claim, uploads/downloads in both directions, group isolation, idempotent retry, cursor behavior, and token refresh. A new focused case then passed against a separate fresh database: two synthetic Auth identities registered and paired, B's marker update was read by A, B's new marker was read by A, and A's tombstone was read by B; final SQL state had two distinct marker UUIDs, two devices and one shared group. This is adapter-level HTTP coverage, not app-installation E2E.

## Android app QA status

The test-only `lib/sync_qa_main.dart` entry point refuses all endpoints except `http://127.0.0.1:55501` and the synthetic local key. A Debug APK was built with beta flavor, target `android-x64`, version `1.8.2-beta` / code 27, and installed additively as `ar.com.suelosar.syncqa`. The artifact and evidence are under `D:\SuelosAR_SyncQA_20261127_01`.

The Pixel 10 Pro (`emulator-5554`, Android 17/API 37) launched the QA app. The app performed local Auth signup, `register_sync_device`, initial reads of markers/measurements/favorites, created a pairing invitation through the app, and created/synchronized two synthetic markers through the app's normal queue and SyncEngine. The simulator's SQL control endpoint showed one auth user, one group, one device and two marker rows with distinct UUIDs, assigned to that device and group. The first marker was present in app-local storage after reboot; after relaunch the same device UUID/group were displayed, the coordinator re-registered it, and the local queue was zero. The local PostgreSQL server was stopped cleanly and restarted; the same user/device/group and both marker rows remained.

The Pixel Tablet (`emulator-5556`, Android 15/API 35) was resumed from its existing profile without wipe. An earlier diagnostic incorrectly passed the package name as an Intent to `resolve-activity`, producing a misleading "No activity found". With the proper `MAIN`/`LAUNCHER` intent and `-p`, Package Manager resolves `ar.com.suelosar.syncqa2/ar.com.suelosar.MainActivity` for owner user 0; the same query returns no activity for secondary user 10. The peer APK was installed additively and started explicitly by component after verifying its package path. Android reported `syncqa2/ar.com.suelosar.MainActivity` in the foreground, and the QA screen showed the local backend ready and the peer device registered. The unrelated `CUENTAS_DE_FATI` AVD was not started.

Flutter unexpectedly wrote APK build output to the repository's existing `build/app/outputs/flutter-apk/app-beta-debug.apk` despite a temporary external `build-dir` setting. This replaced the ignored beta-debug APK previously observed at 680,838,111 bytes. A later QA-peer build overwrote the same path again; the current build output there is package `ar.com.suelosar.syncqa2`, not the normal Beta package. The two QA APKs were copied to D: before the second build: `SuelosAR-SyncQA-debug.apk` SHA-256 `DC491C1B47B15D4FE416D104747425570E3401DF04797DE916A04802F99DF0EA`, and `SuelosAR-SyncQA-Peer-debug.apk` SHA-256 `229ACDF7E466C07128AA0934F7DDDEED9F951D4FF968174B10A047DB668F48F2`. The old ignored APK's original bytes were not preserved. Restore the normal Beta build output before any workflow that assumes `build/app/outputs/flutter-apk/app-beta-debug.apk` is a Beta APK; do not repeat an isolated build until output isolation is proven.

## Current boundary

Verified: all four local SQL migrations on native PostgreSQL 15.20; 46 SQL checks including independent concurrent sessions and invitation expiry; 11 HTTP smoke cases; the existing focused Flutter HTTP-adapter E2E plus the update/tombstone adapter case; and app-level pairing between two independently installed QA clients on Pixel 10 Pro and Pixel Tablet using only the local Auth/PostgREST simulator (`hostedSupabase=false`). Read-only SQL confirmed two distinct auth users and device UUIDs in one group. Each app created/synchronized synthetic markers; the server and both local stores contained the same four distinct marker UUIDs, all server rows were `synced`, and both queues were empty. A controlled local-service outage left one new A operation queued; after the same service/database restarted, the operation uploaded once, both clients downloaded it, the server had four unique markers, and queues returned to zero. Both app processes were restarted without clearing data; device UUIDs, all four local markers, shared group, and empty queues persisted. The separate update/tombstone QA database was removed after exact-content assertions; the app-test database was preserved. No hosted Supabase or Xiaomi operations were touched.

Not verified: marker update and deletion through the two installed QA app UIs (the test-only screen exposes create/sync, not edit/delete); those operations were covered only by the local production-adapter HTTP test. Hosted Supabase behavior and the Xiaomi's pending operations remain untested. The local protocol simulator is not the official Supabase stack, so this validates two-client behavior against isolated local infrastructure, not production Supabase.

The app-level test used the existing `suelosar_devices_20261127` database and left its four synthetic markers, paired identities, and local emulator data intact. The temporary `suelosar_update_delete_20261127` database alone was dropped after verifying it contained only its two synthetic users/devices/markers; the app-test database remained present. The local simulator was stopped cleanly after validation, and the native PostgreSQL data cluster remains available. The peer APK and original QA APK hashes remain unchanged.
