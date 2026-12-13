import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suelosar/services/connectivity_service.dart';
import 'package:suelosar/sync/persistent_sync_queue.dart';
import 'package:suelosar/sync/sync_backend_adapter.dart';
import 'package:suelosar/sync/sync_coordinator.dart';
import 'package:suelosar/sync/sync_engine.dart';
import 'package:suelosar/sync/sync_operation.dart';
import 'package:suelosar/sync/sync_status.dart';

void main() {
  test(
    'unauthorized startup and sync leave queue and retries untouched',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final queue = PersistentSyncQueue(storageKey: 'test.authorization.queue');
      final operation = SyncOperation(
        operationId: 'operation-qa-1',
        uuid: 'marker-qa-1',
        entityType: SyncEntityType.marker,
        operationType: SyncOperationType.create,
        createdAt: DateTime.utc(2026, 1, 1),
        retryCount: 7,
        payloadReference: 'marker:marker-qa-1',
      );
      await queue.enqueue(operation);
      final before = (await queue.readAll())
          .map((item) => item.toJson())
          .toList();
      final connectivity = ConnectivityService();
      final engine = SyncEngine(queue: queue, connectivity: connectivity);
      final backend = _CountingBackend();
      final coordinator = SyncCoordinator(
        engine: engine,
        backend: backend,
        isAuthorized: () => false,
      );

      expect(await coordinator.start(), isFalse);
      expect(await coordinator.synchronizeNow(), isFalse);
      await coordinator.reuploadLocalData();

      final after = (await queue.readAll())
          .map((item) => item.toJson())
          .toList();
      expect(after, before);
      expect(after.single['retryCount'], 7);
      expect(backend.uploadCalls, 0);
      expect(backend.downloadCalls, 0);
      expect(coordinator.isStarted, isFalse);
      expect(engine.status.value, SyncStatus.waitingConnection);

      await coordinator.dispose();
      await engine.dispose();
      await connectivity.dispose();
    },
  );
}

class _CountingBackend implements SyncBackendAdapter {
  int uploadCalls = 0;
  int downloadCalls = 0;

  @override
  Future<void> upload(List<PreparedSyncUpload> batch) async {
    uploadCalls++;
  }

  @override
  Future<SyncDownloadBatch> download(SyncDownloadRequest request) async {
    downloadCalls++;
    return const SyncDownloadBatch(changes: [], nextCursor: null);
  }
}
