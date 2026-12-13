import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:suelosar/models/personal_marker.dart';
import 'package:suelosar/pairing/device_pairing_models.dart';
import 'package:suelosar/pairing/supabase_device_pairing_backend.dart';
import 'package:suelosar/repositories/sync_aware_local_repository.dart';
import 'package:suelosar/services/device_identity_service.dart';
import 'package:suelosar/sync/persistent_sync_queue.dart';
import 'package:suelosar/sync/sync_coordinator.dart';
import 'package:suelosar/sync/sync_engine.dart';
import 'package:suelosar/sync/sync_operation.dart';
import 'package:suelosar/sync/supabase_sync_backend_adapter.dart';
import 'package:suelosar/sync/supabase_sync_config.dart';

const _enabled = bool.fromEnvironment('SUelosAR_SYNC_E2E_TEST');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'isolated anonymous emulator sync creates, updates and tombstones markers',
    (tester) async {
      await DeviceIdentityService.instance.initialize();
      final deviceUuid = DeviceIdentityService.instance.deviceUuid;
      final config = SupabaseSyncConfig.fromEnvironment();
      if (!config.isConfigured) {
        throw StateError('Supabase test defines are unavailable.');
      }

      await Supabase.initialize(
        url: config.url,
        publishableKey: config.publishableKey,
      );
      final client = Supabase.instance.client;
      if (client.auth.currentSession == null) {
        await client.auth.signInAnonymously(data: {'device_uuid': deviceUuid});
      }
      if (client.auth.currentUser?.isAnonymous != true) {
        throw StateError('Refusing to use a non-anonymous Supabase account.');
      }

      final preferences = await SharedPreferences.getInstance();
      const modelKeys = <String>[
        PersonalMarker.storageKey,
        'gis.saved_measurements',
        'gis.favorite_soil_features',
      ];
      final preexistingModels = <String, int>{
        for (final key in modelKeys)
          key: preferences.getStringList(key)?.length ?? 0,
      };
      final queue = PersistentSyncQueue();
      if ((await queue.readAll()).isNotEmpty ||
          preexistingModels.values.any((count) => count != 0)) {
        throw StateError(
          'Emulator data is not empty; refusing to mix test operations with '
          'existing local data.',
        );
      }

      final registration = PairingDeviceRegistration(
        deviceUuid: deviceUuid,
        deviceName: 'SuelosAR Android',
        platform: 'Android',
      );
      final pairing = SupabaseDevicePairingBackend(client);
      // Prevent a test run from silently joining a group with another device.
      final bootstrap = await pairing.registerCurrentDevice(registration);
      final currentDevices = bootstrap.devices
          .where((device) => device.isCurrentDevice)
          .length;
      if (bootstrap.devices.length != 1 || currentDevices != 1) {
        throw StateError(
          'Test group is not isolated to this emulator; no data was created.',
        );
      }
      debugPrint(
        'SYNC_E2E registration ${jsonEncode({
          'group': {'group_uuid': _short(bootstrap.group.groupUuid), 'owner_device_uuid': _short(bootstrap.group.ownerDeviceUuid), 'created_at': bootstrap.group.createdAt.toUtc().toIso8601String()},
          'devices': [
            for (final device in bootstrap.devices) {'device_uuid': _short(device.deviceUuid), 'device_name': device.deviceName, 'platform': device.platform, 'paired_at': device.pairedAt.toUtc().toIso8601String(), 'last_sync_at': device.lastSynchronizationAt?.toUtc().toIso8601String(), 'is_current_device': device.isCurrentDevice},
          ],
        })}',
      );

      final engine = SyncEngine.instance;
      await engine.start();
      if ((await engine.queue.readAll()).isNotEmpty) {
        throw StateError('Queue gained non-test operations during startup.');
      }
      final backend = SupabaseSyncBackendAdapter(
        client: client,
        deviceUuid: deviceUuid,
      );
      final repository = SyncAwareLocalRepository(engine: engine);
      final runId = DateTime.now().toUtc().microsecondsSinceEpoch;

      for (var cycle = 1; cycle <= 2; cycle++) {
        final markers = List<PersonalMarker>.generate(3, (index) {
          final now = DateTime.now().toUtc();
          final id = 'sync-e2e-$runId-$cycle-${index + 1}';
          return PersonalMarker(
            id: id,
            latitude: -34.6 + index * 0.001,
            longitude: -58.4 + index * 0.001,
            name: 'SYNC-E2E-$runId-$cycle-${index + 1}',
            description: 'Dato sintético de prueba; no corresponde a campo.',
            category: PersonalMarkerCategory.observation,
            createdAt: now,
          );
        });
        final uuids = markers.map((marker) => marker.uuid).toList();

        await repository.saveMarkers(markers);
        await _waitFor(
          () async => (await engine.queue.readAll()).length == markers.length,
          reason: 'test markers were not queued',
        );
        final pendingCreates = await engine.queue.readAll();
        expect(
          pendingCreates.map((operation) => operation.operationType),
          everyElement(SyncOperationType.create),
        );
        debugPrint(
          'SYNC_E2E cycle=$cycle pending_before=${pendingCreates.length} '
          'creates=${pendingCreates.length} updates=0 deletes=0',
        );

        await _syncOnce(engine, backend);
        final createdRows = await _fetchRows(client, uuids);
        _expectUniqueRows(createdRows, uuids, deviceUuid);
        expect(
          createdRows.every(
            (row) => row['sync_state'] == 'synced' && row['deleted_at'] == null,
          ),
          isTrue,
        );
        debugPrint(
          'SYNC_E2E cycle=$cycle server_accepted=${createdRows.length} '
          'unique=${createdRows.map((row) => row['uuid']).toSet().length} '
          'queue_after=${(await engine.queue.readAll()).length}',
        );

        final updated = markers.first.copyWith(
          description: 'SYNC-E2E update $runId cycle $cycle',
          updatedAt: DateTime.now().toUtc(),
        );
        await repository.saveMarkers([updated, ...markers.skip(1)]);
        await _waitFor(
          () async => (await engine.queue.readAll()).length == 1,
          reason: 'test update was not queued',
        );
        final pendingUpdate = (await engine.queue.readAll()).single;
        expect(pendingUpdate.operationType, SyncOperationType.update);
        debugPrint('SYNC_E2E cycle=$cycle pending_update=1');

        await _syncOnce(engine, backend);
        final updatedRows = await _fetchRows(client, uuids);
        _expectUniqueRows(updatedRows, uuids, deviceUuid);
        final updatedRow = updatedRows.singleWhere(
          (row) => row['uuid'] == updated.uuid,
        );
        expect(
          (updatedRow['payload'] as Map)['description'],
          'SYNC-E2E update $runId cycle $cycle',
        );
        debugPrint(
          'SYNC_E2E cycle=$cycle upsert_retry_unique_rows=${updatedRows.length} '
          'queue_after=${(await engine.queue.readAll()).length}',
        );

        await repository.saveMarkers(const <PersonalMarker>[]);
        await _waitFor(
          () async => (await engine.queue.readAll()).length == markers.length,
          reason: 'test marker tombstones were not queued',
        );
        final pendingDeletes = await engine.queue.readAll();
        expect(
          pendingDeletes.map((operation) => operation.operationType),
          everyElement(SyncOperationType.delete),
        );
        debugPrint(
          'SYNC_E2E cycle=$cycle pending_deletes_before=${pendingDeletes.length}',
        );

        await _syncOnce(engine, backend);
        final tombstones = await _fetchRows(client, uuids);
        _expectUniqueRows(tombstones, uuids, deviceUuid);
        expect(tombstones.every((row) => row['deleted_at'] != null), isTrue);
        expect(await engine.queue.readAll(), isEmpty);
        expect(
          preferences.getStringList(PersonalMarker.storageKey) ?? const [],
          isEmpty,
        );
        debugPrint(
          'SYNC_E2E cycle=$cycle tombstones_confirmed=${tombstones.length} '
          'queue_after=0',
        );
      }
    },
    skip: !_enabled,
  );
}

Future<void> _syncOnce(
  SyncEngine engine,
  SupabaseSyncBackendAdapter backend,
) async {
  final coordinator = SyncCoordinator(
    engine: engine,
    backend: backend,
    pollInterval: const Duration(hours: 1),
  );
  try {
    await coordinator.start();
    await coordinator.synchronizeNow();
    await _waitFor(
      () async => (await engine.queue.readAll()).isEmpty,
      reason: 'sync did not drain the test queue',
    );
  } finally {
    await coordinator.dispose();
  }
}

Future<List<Map<String, dynamic>>> _fetchRows(
  SupabaseClient client,
  List<String> uuids,
) async {
  final rows = await client
      .from('markers')
      .select('uuid, device_uuid, sync_state, deleted_at, payload')
      .inFilter('uuid', uuids);
  return List<Map<String, dynamic>>.from(rows);
}

void _expectUniqueRows(
  List<Map<String, dynamic>> rows,
  List<String> uuids,
  String deviceUuid,
) {
  expect(rows, hasLength(uuids.length));
  expect(rows.map((row) => row['uuid']).toSet(), containsAll(uuids));
  expect(rows.map((row) => row['uuid']).toSet(), hasLength(uuids.length));
  expect(rows.every((row) => row['device_uuid'] == deviceUuid), isTrue);
}

String _short(String value) => '${value.substring(0, 8)}…';

Future<void> _waitFor(
  FutureOr<bool> Function() predicate, {
  required String reason,
  Duration timeout = const Duration(seconds: 20),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    if (await predicate()) return;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  throw TimeoutException(reason, timeout);
}
