import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suelosar/pairing/device_pairing_backend.dart';
import 'package:suelosar/pairing/device_pairing_models.dart';
import 'package:suelosar/services/connectivity_service.dart';
import 'package:suelosar/services/device_pairing_service.dart';
import 'package:suelosar/sync/initial_history_sync.dart';
import 'package:suelosar/sync/persistent_sync_queue.dart';
import 'package:suelosar/sync/sync_backend_adapter.dart';
import 'package:suelosar/sync/sync_coordinator.dart';
import 'package:suelosar/sync/sync_engine.dart';
import 'package:suelosar/sync/sync_local_merge_store.dart';
import 'package:suelosar/sync/sync_logger.dart';
import 'package:suelosar/sync/sync_operation.dart';
import 'package:suelosar/sync/sync_payload_store.dart';
import 'package:suelosar/sync/sync_status.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('concurrent claims consume a one-use invitation only once', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final server = _SimulatedSyncServer();
    final owner = await _SimulatedIdentity.loadOrCreate(
      storageId: 'owner',
      uuid: '66666666-6666-4666-8666-666666666666',
      authUserId: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',
    );
    final contenderA = await _SimulatedIdentity.loadOrCreate(
      storageId: 'contender-a',
      uuid: '77777777-7777-4777-8777-777777777777',
      authUserId: 'ffffffff-ffff-4fff-8fff-ffffffffffff',
    );
    final contenderB = await _SimulatedIdentity.loadOrCreate(
      storageId: 'contender-b',
      uuid: '88888888-8888-4888-8888-888888888888',
      authUserId: '99999999-9999-4999-8999-999999999999',
    );
    final ownerService = _pairingService(server, owner);
    final serviceA = _pairingService(server, contenderA);
    final serviceB = _pairingService(server, contenderB);

    try {
      await ownerService.start();
      final invitation = await ownerService.createPairingSession();
      await serviceA.start();
      await serviceB.start();

      final results = await Future.wait<bool>([
        _claimSucceeded(serviceA, invitation.token),
        _claimSucceeded(serviceB, invitation.token),
      ]);

      expect(results.where((succeeded) => succeeded), hasLength(1));
      expect(results.where((succeeded) => !succeeded), hasLength(1));
      final ownerGroup = server.groupFor(owner.uuid).groupUuid;
      final winner = serviceA.group?.groupUuid == ownerGroup
          ? contenderA
          : contenderB;
      final loser = winner.uuid == contenderA.uuid ? contenderB : contenderA;
      expect(server.devicesInGroup(ownerGroup), {owner.uuid, winner.uuid});
      expect(server.groupFor(loser.uuid).groupUuid, isNot(ownerGroup));
      expect(
        await _claimSucceeded(
          winner.uuid == contenderA.uuid ? serviceA : serviceB,
          invitation.token,
        ),
        isFalse,
      );
      expect(server.devicesInGroup(ownerGroup), {owner.uuid, winner.uuid});
    } finally {
      ownerService.dispose();
      serviceA.dispose();
      serviceB.dispose();
    }
  });

  test(
    'two isolated identities pair, persist, sync, tombstone and retry',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final server = _SimulatedSyncServer();
      var deviceA = await _SimulatedIdentity.loadOrCreate(
        storageId: 'device-a',
        uuid: '11111111-1111-4111-8111-111111111111',
        authUserId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      );
      var deviceB = await _SimulatedIdentity.loadOrCreate(
        storageId: 'device-b',
        uuid: '22222222-2222-4222-8222-222222222222',
        authUserId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      );

      final pairingA = _pairingService(server, deviceA);
      await pairingA.start();
      final groupA = server.groupFor(deviceA.uuid);
      final invitation = await pairingA.createPairingSession();
      final pairingB = _pairingService(server, deviceB);
      await pairingB.start();
      final groupB = server.groupFor(deviceB.uuid);
      expect(groupA.groupUuid, isNot(groupB.groupUuid));
      await pairingB.pairWithToken(invitation.token);
      expect(pairingB.group?.groupUuid, groupA.groupUuid);
      expect(pairingB.hasPeers, isTrue);
      await pairingA.refreshDevices();
      expect(pairingA.hasPeers, isTrue);
      expect(server.devicesInGroup(groupA.groupUuid), {
        deviceA.uuid,
        deviceB.uuid,
      });
      expect(server.devicesInGroup(groupB.groupUuid), isEmpty);
      expect(
        () => server.register(
          _SimulatedIdentity(
            storageId: 'wrong-auth',
            uuid: deviceA.uuid,
            authUserId: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
            groupUuid: '',
          ),
        ),
        throwsStateError,
      );
      expect(() => server.claim(deviceB, invitation.token), throwsStateError);

      final restoredA = await _SimulatedIdentity.restore('device-a');
      final restoredB = await _SimulatedIdentity.restore('device-b');
      expect(restoredA.uuid, deviceA.uuid);
      expect(restoredB.uuid, deviceB.uuid);
      expect(restoredA.groupUuid, groupA.groupUuid);
      expect(restoredB.groupUuid, groupA.groupUuid);
      final restartedPairingA = _pairingService(server, restoredA);
      final restartedPairingB = _pairingService(server, restoredB);
      await restartedPairingA.start();
      await restartedPairingB.start();
      expect(restartedPairingA.group?.groupUuid, groupA.groupUuid);
      expect(restartedPairingB.group?.groupUuid, groupA.groupUuid);
      expect(restartedPairingA.peerCount, 1);
      expect(restartedPairingB.peerCount, 1);
      expect(server.register(restoredA).groupUuid, groupA.groupUuid);
      expect(server.register(restoredB).groupUuid, groupA.groupUuid);
      expect(server.devicesInGroup(groupA.groupUuid), {
        restoredA.uuid,
        restoredB.uuid,
      });

      final workerA = _SyncWorker(server: server, identity: restoredA);
      final workerB = _SyncWorker(server: server, identity: restoredB);
      await workerA.start();
      await workerB.start();
      final markerUuid = '33333333-3333-4333-8333-333333333333';
      final createdAt = DateTime.utc(2026, 11, 26, 12);
      await workerA.engine.recordLocalChange(
        entityType: SyncEntityType.marker,
        operationType: SyncOperationType.create,
        uuid: markerUuid,
        payload: _payload(markerUuid, 'Creado en A', createdAt),
      );
      expect(await workerA.queue.readAll(), hasLength(1));
      await workerA.sync();
      await workerB.sync();
      expect(await workerA.queue.readAll(), isEmpty);
      expect(
        await workerB.localStore.read(markerUuid),
        containsPair('name', 'Creado en A'),
      );
      expect(server.rowCountFor(groupA.groupUuid), 1);
      expect(
        server.rowFor(groupA.groupUuid, markerUuid)?['device_uuid'],
        deviceA.uuid,
      );

      final updatedAt = createdAt.add(const Duration(minutes: 1));
      await workerB.engine.recordLocalChange(
        entityType: SyncEntityType.marker,
        operationType: SyncOperationType.update,
        uuid: markerUuid,
        payload: _payload(
          markerUuid,
          'Modificado en B',
          createdAt,
          updatedAt: updatedAt,
        ),
      );
      await workerB.sync();
      await workerA.sync();
      expect(await workerB.queue.readAll(), isEmpty);
      expect(
        await workerA.localStore.read(markerUuid),
        containsPair('name', 'Modificado en B'),
      );
      expect(server.rowCountFor(groupA.groupUuid), 1);
      expect(server.rowFor(groupA.groupUuid, markerUuid)?['uuid'], markerUuid);

      final deletedAt = updatedAt.add(const Duration(minutes: 1));
      await workerA.engine.recordLocalChange(
        entityType: SyncEntityType.marker,
        operationType: SyncOperationType.delete,
        uuid: markerUuid,
        payload: _payload(
          markerUuid,
          'Modificado en B',
          createdAt,
          updatedAt: deletedAt,
          deletedAt: deletedAt,
        ),
      );
      await workerA.sync();
      await workerB.sync();
      expect(await workerA.queue.readAll(), isEmpty);
      expect(await workerB.localStore.read(markerUuid), isNull);
      expect(server.rowCountFor(groupA.groupUuid), 1);
      expect(
        server.rowFor(groupA.groupUuid, markerUuid)?['deleted_at'],
        isNotNull,
      );

      final retryUuid = '44444444-4444-4444-8444-444444444444';
      server.failNextUploadFor(deviceB.uuid);
      await workerB.engine.recordLocalChange(
        entityType: SyncEntityType.marker,
        operationType: SyncOperationType.create,
        uuid: retryUuid,
        payload: _payload(retryUuid, 'Reintento sintético', deletedAt),
      );
      await workerB.sync();
      final pending = await workerB.queue.readAll();
      expect(pending, hasLength(1));
      expect(pending.single.retryCount, 1);
      expect(server.rowFor(groupA.groupUuid, retryUuid), isNull);

      await workerB.dispose();
      final restartedB = _SyncWorker(
        server: server,
        identity: await _SimulatedIdentity.restore('device-b'),
      );
      expect(await restartedB.queue.readAll(), hasLength(1));
      expect((await restartedB.queue.readAll()).single.retryCount, 1);
      await restartedB.start();
      await restartedB.sync();
      await workerA.sync();
      expect(await restartedB.queue.readAll(), isEmpty);
      expect(
        await restartedB.localStore.read(retryUuid),
        containsPair('name', 'Reintento sintético'),
      );
      expect(server.rowCountFor(groupA.groupUuid), 2);
      expect(server.acceptedOperations, 4);

      final lostAckUuid = '55555555-5555-4555-8555-555555555555';
      server.failNextUploadAfterCommitFor(deviceA.uuid);
      await workerA.engine.recordLocalChange(
        entityType: SyncEntityType.marker,
        operationType: SyncOperationType.create,
        uuid: lostAckUuid,
        payload: _payload(lostAckUuid, 'Respuesta perdida', deletedAt),
      );
      await workerA.sync();
      expect(await workerA.queue.readAll(), hasLength(1));
      expect(server.rowFor(groupA.groupUuid, lostAckUuid), isNotNull);
      await workerA.dispose();

      final restartedA = _SyncWorker(
        server: server,
        identity: await _SimulatedIdentity.restore('device-a'),
      );
      expect(await restartedA.queue.readAll(), hasLength(1));
      await restartedA.start();
      await restartedA.sync();
      expect(await restartedA.queue.readAll(), isEmpty);
      expect(server.rowCountFor(groupA.groupUuid), 3);
      expect(server.acceptedOperations, 6);
      expect(server.idempotentUpsertCount, 3);

      pairingA.dispose();
      pairingB.dispose();
      restartedPairingA.dispose();
      restartedPairingB.dispose();
      await restartedA.dispose();
      await restartedB.dispose();
    },
  );
}

Future<bool> _claimSucceeded(DevicePairingService service, String token) async {
  try {
    await service.pairWithToken(token);
    return true;
  } catch (_) {
    return false;
  }
}

Map<String, Object?> _payload(
  String uuid,
  String name,
  DateTime createdAt, {
  DateTime? updatedAt,
  DateTime? deletedAt,
}) => <String, Object?>{
  'uuid': uuid,
  'name': name,
  'description': 'Synthetic protocol fixture',
  'createdAt': createdAt.toIso8601String(),
  'updatedAt': (updatedAt ?? createdAt).toIso8601String(),
  'deletedAt': deletedAt?.toIso8601String(),
};

DevicePairingService _pairingService(
  _SimulatedSyncServer server,
  _SimulatedIdentity identity,
) => DevicePairingService(
  backend: _SimulatedPairingBackend(server: server, identity: identity),
  registrationLoader: () async => PairingDeviceRegistration(
    deviceUuid: identity.uuid,
    deviceName: 'Synthetic ${identity.storageId}',
    platform: 'test',
  ),
);

class _SimulatedIdentity {
  const _SimulatedIdentity({
    required this.storageId,
    required this.uuid,
    required this.authUserId,
    required this.groupUuid,
  });

  final String storageId;
  final String uuid;
  final String authUserId;
  final String groupUuid;

  static Future<_SimulatedIdentity> loadOrCreate({
    required String storageId,
    required String uuid,
    required String authUserId,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('$storageId.uuid', uuid);
    await preferences.setString('$storageId.auth_user', authUserId);
    return _SimulatedIdentity(
      storageId: storageId,
      uuid: uuid,
      authUserId: authUserId,
      groupUuid: '',
    );
  }

  static Future<_SimulatedIdentity> restore(String storageId) async {
    final preferences = await SharedPreferences.getInstance();
    return _SimulatedIdentity(
      storageId: storageId,
      uuid: preferences.getString('$storageId.uuid')!,
      authUserId: preferences.getString('$storageId.auth_user')!,
      groupUuid: preferences.getString('$storageId.group') ?? '',
    );
  }

  Future<_SimulatedIdentity> withGroup(String value) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('$storageId.group', value);
    return _SimulatedIdentity(
      storageId: storageId,
      uuid: uuid,
      authUserId: authUserId,
      groupUuid: value,
    );
  }
}

class _SimulatedSyncServer {
  final Map<String, _RegisteredDevice> _devices = {};
  final Map<String, Map<String, Map<String, Object?>>> _rows = {};
  final Map<String, String> _tokens = {};
  final Map<String, int> _failedUploads = {};
  final Map<String, int> _failedAfterCommit = {};
  int _nextGroup = 0;
  int _nextToken = 0;
  int acceptedOperations = 0;
  int idempotentUpsertCount = 0;

  SyncGroup register(_SimulatedIdentity identity) {
    final existing = _devices[identity.uuid];
    if (existing != null) {
      if (existing.authUserId != identity.authUserId) {
        throw StateError(
          'simulated P0001: device identity belongs to another auth user',
        );
      }
      return SyncGroup(
        groupUuid: existing.groupUuid,
        ownerDeviceUuid: existing.ownerDeviceUuid,
        createdAt: existing.createdAt,
      );
    }
    final groupUuid = _uuid(++_nextGroup);
    final group = SyncGroup(
      groupUuid: groupUuid,
      ownerDeviceUuid: identity.uuid,
      createdAt: DateTime.utc(2026, 11, 26),
    );
    _devices[identity.uuid] = _RegisteredDevice(
      uuid: identity.uuid,
      authUserId: identity.authUserId,
      groupUuid: groupUuid,
      ownerDeviceUuid: identity.uuid,
      createdAt: group.createdAt,
    );
    _rows.putIfAbsent(groupUuid, () => {});
    return group;
  }

  SyncGroup groupFor(String deviceUuid) {
    final device = _devices[deviceUuid];
    if (device == null) throw StateError('simulated device not registered');
    return SyncGroup(
      groupUuid: device.groupUuid,
      ownerDeviceUuid: device.ownerDeviceUuid,
      createdAt: device.createdAt,
    );
  }

  PairingSession createPairingSession(_SimulatedIdentity identity) {
    final device = _requireDevice(identity);
    final token = 'sim-token-${++_nextToken}';
    _tokens[token] = device.groupUuid;
    return PairingSession(
      token: token,
      pairingCode: '${100000 + _nextToken}',
      expiresAt: DateTime.utc(2030),
    );
  }

  PairingClaimResult claim(_SimulatedIdentity identity, String token) {
    final groupUuid = _tokens.remove(token);
    if (groupUuid == null) throw StateError('simulated invalid pairing token');
    final device = _requireDevice(identity);
    device.groupUuid = groupUuid;
    final devices = devicesInGroup(groupUuid)
        .map(
          (uuid) => PairedDevice(
            deviceUuid: uuid,
            deviceName: 'Synthetic device',
            platform: 'test',
            pairedAt: DateTime.utc(2026, 11, 26),
            isCurrentDevice: uuid == identity.uuid,
          ),
        )
        .toList(growable: false);
    final owner = _devices.values.firstWhere(
      (item) => item.groupUuid == groupUuid,
    );
    return PairingClaimResult(
      group: SyncGroup(
        groupUuid: groupUuid,
        ownerDeviceUuid: owner.ownerDeviceUuid,
        createdAt: owner.createdAt,
      ),
      devices: devices,
    );
  }

  List<PairedDevice> listPairedDevices(String currentDeviceUuid) {
    final groupUuid = _devices[currentDeviceUuid]?.groupUuid;
    if (groupUuid == null) {
      throw StateError('simulated device is not registered');
    }
    return devicesInGroup(groupUuid)
        .map(
          (uuid) => PairedDevice(
            deviceUuid: uuid,
            deviceName: 'Synthetic device',
            platform: 'test',
            pairedAt: DateTime.utc(2026, 11, 26),
            isCurrentDevice: uuid == currentDeviceUuid,
          ),
        )
        .toList(growable: false);
  }

  Set<String> devicesInGroup(String groupUuid) => _devices.values
      .where((device) => device.groupUuid == groupUuid)
      .map((device) => device.uuid)
      .toSet();

  void failNextUploadFor(String deviceUuid) => _failedUploads[deviceUuid] = 1;

  void failNextUploadAfterCommitFor(String deviceUuid) =>
      _failedAfterCommit[deviceUuid] = 1;

  Future<void> upload(String deviceUuid, List<PreparedSyncUpload> batch) async {
    final device = _devices[deviceUuid];
    if (device == null) throw StateError('simulated device is not registered');
    final failures = _failedUploads[deviceUuid] ?? 0;
    if (failures > 0) {
      _failedUploads[deviceUuid] = failures - 1;
      throw StateError('simulated temporary transport failure');
    }
    final groupRows = _rows.putIfAbsent(device.groupUuid, () => {});
    for (final item in batch) {
      final previous = groupRows[item.operation.uuid];
      if (previous != null) idempotentUpsertCount++;
      final updatedAt = item.payload['updatedAt']?.toString();
      final previousUpdatedAt = previous?['updated_at']?.toString();
      if (previousUpdatedAt != null &&
          updatedAt != null &&
          DateTime.parse(updatedAt)
              .isBefore(DateTime.parse(previousUpdatedAt))) {
        continue;
      }
      groupRows[item.operation.uuid] = <String, Object?>{
        'uuid': item.operation.uuid,
        'device_uuid': deviceUuid,
        'group_uuid': device.groupUuid,
        'created_at': item.payload['createdAt'],
        'updated_at': item.payload['updatedAt'],
        'deleted_at': item.payload['deletedAt'],
        'sync_state': 'synced',
        'payload': Map<String, Object?>.from(item.payload),
      };
      acceptedOperations++;
    }
    final lostResponses = _failedAfterCommit[deviceUuid] ?? 0;
    if (lostResponses > 0) {
      _failedAfterCommit[deviceUuid] = lostResponses - 1;
      throw StateError('simulated response lost after server commit');
    }
  }

  SyncDownloadBatch download(String deviceUuid) {
    final device = _devices[deviceUuid];
    if (device == null) throw StateError('simulated device is not registered');
    final rows =
        _rows[device.groupUuid]?.values ?? const <Map<String, Object?>>[];
    return SyncDownloadBatch(
      changes: rows
          .map(
            (row) => <String, Object?>{
              'entityType': SyncEntityType.marker.name,
              'uuid': row['uuid'],
              'deviceUuid': row['device_uuid'],
              'createdAt': row['created_at'],
              'updatedAt': row['updated_at'],
              'deletedAt': row['deleted_at'],
              'syncState': row['sync_state'],
              'payload': row['payload'],
            },
          )
          .toList(growable: false),
      nextCursor: null,
    );
  }

  int rowCountFor(String groupUuid) => _rows[groupUuid]?.length ?? 0;

  Map<String, Object?>? rowFor(String groupUuid, String uuid) =>
      _rows[groupUuid]?[uuid];

  _RegisteredDevice _requireDevice(_SimulatedIdentity identity) {
    final device = _devices[identity.uuid];
    if (device == null || device.authUserId != identity.authUserId) {
      throw StateError(
        'simulated device identity is not registered to auth user',
      );
    }
    return device;
  }

  String _uuid(int sequence) =>
      '00000000-0000-4000-8000-${sequence.toString().padLeft(12, '0')}';
}

class _SimulatedPairingBackend implements DevicePairingBackend {
  const _SimulatedPairingBackend({
    required this.server,
    required this.identity,
  });

  final _SimulatedSyncServer server;
  final _SimulatedIdentity identity;

  @override
  bool get isConfigured => true;

  @override
  Future<PairingBootstrapResult> registerCurrentDevice(
    PairingDeviceRegistration registration,
  ) async {
    if (registration.deviceUuid != identity.uuid) {
      throw StateError('simulated UUID does not match the identity');
    }
    final group = server.register(identity);
    await identity.withGroup(group.groupUuid);
    return PairingBootstrapResult(
      group: group,
      devices: server.listPairedDevices(identity.uuid),
    );
  }

  @override
  Future<PairingSession> createPairingSession(
    PairingDeviceRegistration registration,
  ) async => server.createPairingSession(identity);

  @override
  Future<PairingClaimResult> claimPairingToken({
    required PairingDeviceRegistration registration,
    String? token,
    String? pairingCode,
  }) async {
    if (registration.deviceUuid != identity.uuid || token == null) {
      throw StateError('simulated claim requires this identity and token');
    }
    final result = server.claim(identity, token);
    await identity.withGroup(result.group.groupUuid);
    return result;
  }

  @override
  Future<List<PairedDevice>> listDevices(String currentDeviceUuid) async =>
      server.listPairedDevices(currentDeviceUuid);

  @override
  Future<void> removeDevice({
    required String deviceUuid,
    required String currentDeviceUuid,
  }) async {
    throw UnsupportedError('Device removal is not part of this simulation.');
  }

  @override
  Future<PairedDevice> renameDevice({
    required String deviceUuid,
    required String deviceName,
    required String currentDeviceUuid,
  }) async {
    final device = server
        .listPairedDevices(currentDeviceUuid)
        .firstWhere((candidate) => candidate.deviceUuid == deviceUuid);
    return device.copyWith(deviceName: deviceName);
  }
}

class _RegisteredDevice {
  _RegisteredDevice({
    required this.uuid,
    required this.authUserId,
    required this.groupUuid,
    required this.ownerDeviceUuid,
    required this.createdAt,
  });

  final String uuid;
  final String authUserId;
  String groupUuid;
  final String ownerDeviceUuid;
  final DateTime createdAt;
}

class _SimulatedAdapter implements SyncBackendAdapter {
  const _SimulatedAdapter({required this.server, required this.deviceUuid});

  final _SimulatedSyncServer server;
  final String deviceUuid;

  @override
  Future<void> upload(List<PreparedSyncUpload> batch) =>
      server.upload(deviceUuid, batch);

  @override
  Future<SyncDownloadBatch> download(SyncDownloadRequest request) async =>
      server.download(deviceUuid);
}

class _SyncWorker {
  _SyncWorker({required this.server, required this.identity}) {
    final queue = PersistentSyncQueue(
      storageKey: '${identity.storageId}.operation_queue',
    );
    final adapter = _SimulatedAdapter(
      server: server,
      deviceUuid: identity.uuid,
    );
    engine = SyncEngine(
      queue: queue,
      payloadStore: const SyncPayloadStore(),
      connectivity: ConnectivityService(
        initialStatus: ConnectivityStatus.online,
      ),
      logger: SyncLogger(sink: (_) {}),
    );
    localStore = _ScopedLocalStore('${identity.storageId}.local_records');
    coordinator = SyncCoordinator(
      engine: engine,
      backend: adapter,
      localStore: localStore,
      initialHistorySync: _NoopHistorySync(engine: engine, backend: adapter),
      logger: SyncLogger(sink: (_) {}),
      pollInterval: const Duration(days: 1),
    );
  }

  final _SimulatedSyncServer server;
  final _SimulatedIdentity identity;
  late final SyncEngine engine;
  late final PersistentSyncQueue queue = engine.queue;
  late final _ScopedLocalStore localStore;
  late final SyncCoordinator coordinator;

  Future<void> start() async {
    final started = await coordinator.start();
    if (!started) throw StateError('Sync worker was not authorized to start.');
    await _waitForWorkerSync(this);
  }

  Future<void> sync() async {
    if (!coordinator.isStarted) {
      throw StateError('Sync worker must be started before synchronization.');
    }
    if ((await queue.readAll()).isNotEmpty) {
      await _waitForWorkerSync(this);
      return;
    }
    await coordinator.synchronizeNow();
  }

  Future<void> dispose() async {
    await coordinator.dispose();
    await engine.dispose();
  }
}

Future<void> _waitForWorkerSync(_SyncWorker worker) async {
  for (var attempt = 0; attempt < 200; attempt++) {
    final pending = await worker.queue.readAll();
    final status = worker.engine.status.value;
    if (status == SyncStatus.error ||
        status == SyncStatus.waitingConnection ||
        (pending.isEmpty && status == SyncStatus.completed)) {
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  fail('Sync worker did not finish its queued synchronization.');
}

class _NoopHistorySync extends InitialHistorySync {
  _NoopHistorySync({required super.engine, required super.backend});

  @override
  Future<void> prepareIfNeeded() async {}

  @override
  void recordUploaded(Iterable<PreparedSyncUpload> uploaded) {}

  @override
  Future<void> completeIfQueueEmpty() async {}
}

class _ScopedLocalStore extends SyncLocalMergeStore {
  _ScopedLocalStore(this.storageKey);

  final String storageKey;

  Future<Map<String, Map<String, Object?>>> _read() async {
    final preferences = await SharedPreferences.getInstance();
    final records = <String, Map<String, Object?>>{};
    for (final item in preferences.getStringList(storageKey) ?? const []) {
      final decoded = jsonDecode(item);
      if (decoded is Map<String, dynamic>) {
        records[decoded['uuid'].toString()] = Map<String, Object?>.from(
          decoded,
        );
      }
    }
    return records;
  }

  Future<Map<String, Object?>?> read(String uuid) async =>
      (await _read())[uuid];

  @override
  Future<void> markUploaded(Iterable<PreparedSyncUpload> uploaded) async {
    final records = await _read();
    for (final item in uploaded) {
      final current = records[item.operation.uuid];
      if (current != null) current['syncState'] = 'synced';
    }
    await _write(records);
  }

  @override
  Future<void> mergeRemoteChanges(
    Iterable<Map<String, Object?>> changes,
  ) async {
    final records = await _read();
    for (final change in changes) {
      final uuid = change['uuid']?.toString() ?? '';
      if (uuid.isEmpty) continue;
      if (change['deletedAt'] != null) {
        records.remove(uuid);
        continue;
      }
      final payload = change['payload'];
      if (payload is! Map) continue;
      records[uuid] = <String, Object?>{
        ...Map<String, Object?>.from(payload),
        'uuid': uuid,
        'createdAt': change['createdAt'],
        'updatedAt': change['updatedAt'],
        'deletedAt': change['deletedAt'],
        'syncState': 'synced',
      };
    }
    await _write(records);
  }

  Future<void> _write(Map<String, Map<String, Object?>> records) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(
      storageKey,
      records.values.map(jsonEncode).toList(growable: false),
    );
  }
}
