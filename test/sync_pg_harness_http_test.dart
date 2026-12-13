import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:suelosar/pairing/device_pairing_models.dart';
import 'package:suelosar/pairing/supabase_device_pairing_backend.dart';
import 'package:suelosar/sync/supabase_sync_backend_adapter.dart';
import 'package:suelosar/sync/sync_backend_adapter.dart';
import 'package:suelosar/sync/sync_operation.dart';
import 'package:suelosar/sync/uuid_v4.dart';

const _localHarnessUrl = 'http://127.0.0.1:55501';
const _localHarnessKey = 'local-syncqa-public-key-v1';
const _configuredUrl = String.fromEnvironment('SUPABASE_URL');
const _configuredKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
const _localHarnessOnly =
    _configuredUrl == _localHarnessUrl && _configuredKey == _localHarnessKey;
const _localHarnessSkip = _localHarnessOnly
    ? false
    : 'Local HTTP harness only. Start tool/sync_pg_harness/serve.mjs and pass '
          'the loopback SUPABASE_URL and local-syncqa-public-key-v1 define.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('production adapters propagate marker updates and tombstones across a paired group', () async {
    const url = String.fromEnvironment('SUPABASE_URL');
    const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
    expect(url, 'http://127.0.0.1:55501');
    expect(key, 'local-syncqa-public-key-v1');
    await HttpOverrides.runWithHttpOverrides(() async {
      final deviceA = PairingDeviceRegistration(
        deviceUuid: UuidV4.generate(),
        deviceName: 'SYNC-QA update A',
        platform: 'Flutter adapter HTTP QA',
      );
      final deviceB = PairingDeviceRegistration(
        deviceUuid: UuidV4.generate(),
        deviceName: 'SYNC-QA update B',
        platform: 'Flutter adapter HTTP QA',
      );
      final clientA = _localClient(url, key);
      final clientB = _localClient(url, key);
      try {
        await clientA.auth.signInAnonymously(
          data: {'device_uuid': deviceA.deviceUuid},
        );
        await clientB.auth.signInAnonymously(
          data: {'device_uuid': deviceB.deviceUuid},
        );
        expect(
          clientA.auth.currentUser!.id,
          isNot(clientB.auth.currentUser!.id),
        );

        final pairingA = SupabaseDevicePairingBackend(clientA);
        final pairingB = SupabaseDevicePairingBackend(clientB);
        final groupA = await pairingA.registerCurrentDevice(deviceA);
        await pairingB.registerCurrentDevice(deviceB);
        final invitation = await pairingA.createPairingSession(deviceA);
        final claimed = await pairingB.claimPairingToken(
          registration: deviceB,
          pairingCode: invitation.pairingCode,
        );
        expect(claimed.group.groupUuid, groupA.group.groupUuid);
        expect(claimed.devices.map((device) => device.deviceUuid).toSet(), {
          deviceA.deviceUuid,
          deviceB.deviceUuid,
        });

        final adapterA = SupabaseSyncBackendAdapter(
          client: clientA,
          deviceUuid: deviceA.deviceUuid,
        );
        final adapterB = SupabaseSyncBackendAdapter(
          client: clientB,
          deviceUuid: deviceB.deviceUuid,
        );
        final createdAt = DateTime.now().toUtc();
        final markerUuid = UuidV4.generate();
        final initialPayload = _markerPayload(
          markerUuid,
          'SYNC-QA creado en A',
          createdAt,
          createdAt,
        );
        await adapterA.upload([
          _markerUpload(
            markerUuid,
            SyncOperationType.create,
            createdAt,
            initialPayload,
          ),
        ]);
        final initialA = await adapterA.download(const SyncDownloadRequest());
        final initialB = await adapterB.download(const SyncDownloadRequest());
        expect(
          initialB.changes.single['payload'],
          containsPair('name', 'SYNC-QA creado en A'),
        );

        final updatedAt = createdAt.add(const Duration(seconds: 1));
        await adapterB.upload([
          _markerUpload(
            markerUuid,
            SyncOperationType.update,
            updatedAt,
            _markerPayload(
              markerUuid,
              'SYNC-QA modificado en B',
              createdAt,
              updatedAt,
            ),
          ),
        ]);
        final updateAtA = await adapterA.download(
          SyncDownloadRequest(cursor: initialA.nextCursor),
        );
        expect(updateAtA.changes, hasLength(1));
        expect(
          updateAtA.changes.single['payload'],
          containsPair('name', 'SYNC-QA modificado en B'),
        );

        final secondUuid = UuidV4.generate();
        final secondCreatedAt = createdAt.add(const Duration(seconds: 2));
        await adapterB.upload([
          _markerUpload(
            secondUuid,
            SyncOperationType.create,
            secondCreatedAt,
            _markerPayload(
              secondUuid,
              'SYNC-QA segundo marker en B',
              secondCreatedAt,
              secondCreatedAt,
            ),
          ),
        ]);
        final secondAtA = await adapterA.download(
          SyncDownloadRequest(cursor: updateAtA.nextCursor),
        );
        expect(secondAtA.changes.map((change) => change['uuid']), [secondUuid]);

        final deletedAt = createdAt.add(const Duration(seconds: 3));
        await adapterA.upload([
          _markerUpload(
            markerUuid,
            SyncOperationType.delete,
            deletedAt,
            _markerPayload(
              markerUuid,
              'SYNC-QA modificado en B',
              createdAt,
              deletedAt,
              deletedAt: deletedAt,
            ),
          ),
        ]);
        final changesAtB = await adapterB.download(
          SyncDownloadRequest(cursor: initialB.nextCursor),
        );
        final deletedAtB = changesAtB.changes.singleWhere(
          (change) => change['uuid'] == markerUuid,
        );
        expect(deletedAtB['deletedAt'], isNotNull);
        expect(changesAtB.changes.map((change) => change['uuid']).toSet(), {
          markerUuid,
          secondUuid,
        });

        final fullA = await adapterA.download(const SyncDownloadRequest());
        expect(fullA.changes, hasLength(2));
        expect(fullA.changes.map((change) => change['uuid']).toSet(), {
          markerUuid,
          secondUuid,
        });
        expect(
          fullA.changes.singleWhere(
            (change) => change['uuid'] == markerUuid,
          )['deletedAt'],
          isNotNull,
        );
      } finally {
        await clientA.dispose();
        await clientB.dispose();
      }
    }, _LocalNetworkHttpOverrides());
  }, skip: _localHarnessSkip);

  test('production Supabase adapters pair and sync against local PostgreSQL HTTP QA', () async {
    const url = String.fromEnvironment('SUPABASE_URL');
    const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
    expect(url, 'http://127.0.0.1:55501');
    expect(key, 'local-syncqa-public-key-v1');
    await HttpOverrides.runWithHttpOverrides(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});

      final deviceA = PairingDeviceRegistration(
        deviceUuid: UuidV4.generate(),
        deviceName: 'Flutter QA A',
        platform: 'Flutter integration test',
      );
      final deviceB = PairingDeviceRegistration(
        deviceUuid: UuidV4.generate(),
        deviceName: 'Flutter QA B',
        platform: 'Flutter integration test',
      );
      final outsider = PairingDeviceRegistration(
        deviceUuid: UuidV4.generate(),
        deviceName: 'Flutter QA outsider',
        platform: 'Flutter integration test',
      );
      final clients = [
        SupabaseClient(
          url,
          key,
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
        SupabaseClient(
          url,
          key,
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
        SupabaseClient(
          url,
          key,
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      ];
      try {
        for (final pair in [
          (clients[0], deviceA),
          (clients[1], deviceB),
          (clients[2], outsider),
        ]) {
          await pair.$1.auth.signInAnonymously(
            data: {'device_uuid': pair.$2.deviceUuid},
          );
        }
        final users = clients
            .map((client) => client.auth.currentUser!.id)
            .toSet();
        expect(users, hasLength(3));
        final userAId = clients[0].auth.currentUser!.id;

        final pairingA = SupabaseDevicePairingBackend(clients[0]);
        final pairingB = SupabaseDevicePairingBackend(clients[1]);
        final pairingOutsider = SupabaseDevicePairingBackend(clients[2]);
        final bootstrapA = await pairingA.registerCurrentDevice(deviceA);
        final bootstrapB = await pairingB.registerCurrentDevice(deviceB);
        final bootstrapOutsider = await pairingOutsider.registerCurrentDevice(
          outsider,
        );
        expect(bootstrapA.group.groupUuid, isNot(bootstrapB.group.groupUuid));
        expect(
          bootstrapOutsider.group.groupUuid,
          isNot(bootstrapA.group.groupUuid),
        );

        final invitation = await pairingA.createPairingSession(deviceA);
        final claimed = await pairingB.claimPairingToken(
          registration: deviceB,
          pairingCode: invitation.pairingCode,
        );
        expect(claimed.group.groupUuid, bootstrapA.group.groupUuid);
        expect(
          claimed.devices.map((item) => item.deviceUuid),
          containsAll([deviceA.deviceUuid, deviceB.deviceUuid]),
        );

        final markerUuid = UuidV4.generate();
        final createdAt = DateTime.now().toUtc();
        final payload = <String, Object?>{
          'uuid': markerUuid,
          'name': 'Flutter adapter QA marker',
          'latitude': -34.6,
          'longitude': -58.4,
          'createdAt': createdAt.toIso8601String(),
          'updatedAt': createdAt.toIso8601String(),
          'deletedAt': null,
          'syncState': 'pendingUpload',
        };
        final upload = PreparedSyncUpload(
          operation: SyncOperation(
            operationId: UuidV4.generate(),
            uuid: markerUuid,
            entityType: SyncEntityType.marker,
            operationType: SyncOperationType.create,
            createdAt: createdAt,
            retryCount: 0,
            payloadReference: 'test:$markerUuid',
          ),
          payload: payload,
        );
        final adapterA = SupabaseSyncBackendAdapter(
          client: clients[0],
          deviceUuid: deviceA.deviceUuid,
        );
        final adapterB = SupabaseSyncBackendAdapter(
          client: clients[1],
          deviceUuid: deviceB.deviceUuid,
        );
        await adapterA.upload([upload]);
        final downloadedB = await adapterB.download(
          const SyncDownloadRequest(),
        );
        expect(downloadedB.changes.single['uuid'], markerUuid);
        expect(
          downloadedB.changes.single['payload'],
          containsPair('name', 'Flutter adapter QA marker'),
        );
        expect(downloadedB.nextCursor, isNotNull);

        final markerFromB = UuidV4.generate();
        final secondCreatedAt = DateTime.now().toUtc();
        final uploadFromB = PreparedSyncUpload(
          operation: SyncOperation(
            operationId: UuidV4.generate(),
            uuid: markerFromB,
            entityType: SyncEntityType.marker,
            operationType: SyncOperationType.create,
            createdAt: secondCreatedAt,
            retryCount: 0,
            payloadReference: 'test:$markerFromB',
          ),
          payload: <String, Object?>{
            'uuid': markerFromB,
            'name': 'Flutter adapter QA marker from B',
            'latitude': -31.4,
            'longitude': -64.2,
            'createdAt': secondCreatedAt.toIso8601String(),
            'updatedAt': secondCreatedAt.toIso8601String(),
            'deletedAt': null,
            'syncState': 'pendingUpload',
          },
        );
        await adapterB.upload([uploadFromB]);
        final downloadedA = await adapterA.download(
          const SyncDownloadRequest(),
        );
        expect(
          downloadedA.changes.map((item) => item['uuid']),
          containsAll([markerUuid, markerFromB]),
        );

        final isolated = await SupabaseSyncBackendAdapter(
          client: clients[2],
          deviceUuid: outsider.deviceUuid,
        ).download(const SyncDownloadRequest());
        expect(isolated.changes, isEmpty);

        await adapterA.upload([upload]);
        final afterRetry = await adapterB.download(const SyncDownloadRequest());
        expect(afterRetry.changes, hasLength(2));
        expect(
          afterRetry.changes.where((item) => item['uuid'] == markerUuid),
          hasLength(1),
        );
        final afterCursor = await adapterA.download(
          SyncDownloadRequest(cursor: downloadedA.nextCursor),
        );
        expect(afterCursor.changes, isEmpty);

        final refreshed = await clients[0].auth.refreshSession();
        expect(refreshed.session, isNotNull);
        expect(clients[0].auth.currentUser?.id, userAId);
      } finally {
        for (final client in clients) {
          await client.dispose();
        }
      }
    }, _LocalNetworkHttpOverrides());
  }, skip: _localHarnessSkip);
}

SupabaseClient _localClient(String url, String key) => SupabaseClient(
  url,
  key,
  authOptions: const AuthClientOptions(autoRefreshToken: false),
);

PreparedSyncUpload _markerUpload(
  String uuid,
  SyncOperationType operationType,
  DateTime createdAt,
  Map<String, Object?> payload,
) => PreparedSyncUpload(
  operation: SyncOperation(
    operationId: UuidV4.generate(),
    uuid: uuid,
    entityType: SyncEntityType.marker,
    operationType: operationType,
    createdAt: createdAt,
    retryCount: 0,
    payloadReference: 'sync-qa:$uuid:${UuidV4.generate()}',
  ),
  payload: payload,
);

Map<String, Object?> _markerPayload(
  String uuid,
  String name,
  DateTime createdAt,
  DateTime updatedAt, {
  DateTime? deletedAt,
}) => <String, Object?>{
  'uuid': uuid,
  'name': name,
  'description': 'Synthetic SYNC-QA only',
  'category': 'observation',
  'latitude': -34.6,
  'longitude': -58.4,
  'createdAt': createdAt.toIso8601String(),
  'updatedAt': updatedAt.toIso8601String(),
  'deletedAt': deletedAt?.toIso8601String(),
  'syncState': 'pendingUpload',
};

class _LocalNetworkHttpOverrides extends HttpOverrides {
  // Flutter's test binding installs a fake HTTP client; the real client is
  // required here to exercise the local loopback protocol simulator.
  @override
  // ignore: unnecessary_overrides
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context);
}
