# SuelosAR Hosted Supabase QA APK

The `hostedQa` Android flavor is a separate, read-only diagnostic app with
application ID `ar.com.suelosar.hostedqa`. It checks the configured project's
Supabase Auth health endpoint. It does not sign in, register a device, create a
pairing, read user tables, queue operations, or write markers.

## Build

From the repository root, with `.vscode/supabase.env.json` present:

```powershell
flutter build apk --debug --flavor hostedQa `
  --target lib/sync_hosted_qa_main.dart `
  --dart-define-from-file=.vscode/supabase.env.json `
  --build-dir D:\SuelosAR_HostedSyncQA_<unique-id>
```

The defines file is local and must not be printed, copied into the APK as a
file, or committed. The public Supabase key is compiled into the client as
normal; it is not a service-role key.

## Safety boundary

The configured endpoint is `ldmnlgeqcriebrwhrgdl.supabase.co`, which is also the
project configured for the normal application build. It has not been confirmed
as an isolated QA project. Therefore this flavor intentionally has no login,
write, pairing, or sync controls.

On the Xiaomi 2312DRA50G (Android 16), the QA app was installed and brought to
the foreground. Its screen showed `/auth/v1/health` returning HTTP 200. This
proves that this device reached the project's Auth health endpoint; it does not
prove database access, RPC availability, pairing, RLS, or synchronization.

### PostgREST 401 diagnosis (read-only)

The current key is a client publishable key. A GET to `/rest/v1/` returned
HTTP 401 with `Secret API key required`. This OpenAPI root intentionally accepts
only secret keys; that response is expected for a mobile client and is not a
valid test of the app's database access. Never put a secret key in the APK.

Read-only GET probes with `limit=0` to the required table routes, sent with the
publishable key and no user session, returned HTTP 401 / PostgreSQL `42501`:

```text
permission denied for table markers
permission denied for table paired_devices
```

The response's hint suggests granting SELECT to `anon`; do not do that. These
requests have no authenticated-user JWT and are evaluated as role `anon`. The
local migrations intentionally reserve synchronized-table access and pairing
RPC execution for `authenticated`; therefore this result is consistent with
that design, but it does not prove the hosted project's actual grants or RLS.
The QA app itself calls only Auth health and did not make these PostgREST
requests on-device. No row data was requested (`limit=0`), and no RPC was
invoked.

To verify the actual hosted schema without writes, first confirm the project
reference in the Supabase Dashboard, then run the SELECT-only inventory in
[`../supabase/diagnostics/hosted_sync_readonly_audit.sql`](../supabase/diagnostics/hosted_sync_readonly_audit.sql)
using the Dashboard SQL Editor. It checks migration history, table existence,
RLS state, policies, role privileges, RPC signatures/EXECUTE privileges, and
the auth.users registration trigger. It does not inspect application rows or
invoke a function. Compare its output with the committed migrations before any
QA sign-in or write test. A dedicated isolated Supabase QA project is preferred;
until then, this configured project is not approved for writes. The local
protocol simulator and its evidence are documented in
[`SUPABASE_LOCAL_PAIRING_SQL_QA_20261126.md`](SUPABASE_LOCAL_PAIRING_SQL_QA_20261126.md);
that simulator is not hosted Supabase.

Do not enable writes or use the production `main.dart` entrypoint for a QA
write test until a dedicated isolated Supabase project and its schema have been
verified. Use a QA-specific defines file, a separately reviewed write-enabled
entrypoint, and synthetic identities/data only.

## Xiaomi installation boundary

This package is installed alongside stable SuelosAR because its package ID is
different. On the first attempt Android returned
`INSTALL_FAILED_USER_RESTRICTED: Install canceled by user`; after the user was
ready to accept, retrying the same APK succeeded. No MIUI security setting was
changed. Android confirms the QA package is foregrounded. The stable package
`ar.com.suelosar` remains installed with version `1.8.1` / code 28 and its
previous `lastUpdateTime`; it was not opened or modified. No stable data or
queue was inspected or changed.

## Prepared artifact

- APK: `D:\SuelosAR_HostedSyncQA_20261127_01\SuelosAR-HostedSyncQA-arm64.apk`
- Package: `ar.com.suelosar.hostedqa`
- Version: `1.8.2-hosted-qa` (version code 27)
- ABI: arm64-v8a
- SHA-256: `C171E9A545C169411FE613C55D6DA8D90822DA0B63B7CCFF7D4AD624DAA0F379`
- Signature: Android Debug certificate, SHA-256
  `70f863d763320c573eaaafc609229a2262a47f4a080293990777e6f1e3946924`

The APK and its hash were preserved; no rebuild was needed. The Xiaomi Auth
health result is captured in
`D:\SuelosAR_HostedSyncQA_20261127_01\xiaomi-hostedqa-health.png`.
