import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../analytics/analytics_service.dart';
import '../services/connectivity_service.dart';
import 'initial_history_sync.dart';
import 'sync_backend_adapter.dart';
import 'sync_engine.dart';
import 'sync_local_merge_store.dart';
import 'sync_logger.dart';
import 'sync_status.dart';
import 'supabase_sync_backend_adapter.dart';
import 'sync_storage_keys.dart';

class SyncCoordinator {
  SyncCoordinator({
    required this.engine,
    required this.backend,
    this.localStore = const SyncLocalMergeStore(),
    InitialHistorySync? initialHistorySync,
    SyncLogger? logger,
    this.pollInterval = const Duration(seconds: 30),
    bool Function()? isAuthorized,
  }) : _isAuthorized = isAuthorized ?? _alwaysAuthorized,
       _logger = logger ?? SyncLogger.instance,
       initialHistorySync =
           initialHistorySync ??
           InitialHistorySync(
             engine: engine,
             backend: backend,
             localStore: localStore,
             logger: logger,
           );

  static const String cursorStorageKey = SyncStorageKeys.lastDownloadCursor;
  static const String lastSuccessfulSyncStorageKey =
      SyncStorageKeys.lastSuccessfulSync;
  static const String lastErrorStorageKey = SyncStorageKeys.lastError;

  final SyncEngine engine;
  final SyncBackendAdapter backend;
  final SyncLocalMergeStore localStore;
  final InitialHistorySync initialHistorySync;
  final SyncLogger _logger;
  final Duration pollInterval;
  final bool Function() _isAuthorized;
  Timer? _pollTimer;
  Timer? _retryTimer;
  StreamSubscription<ConnectivityStatus>? _connectivitySubscription;
  StreamSubscription<void>? _localChangeSubscription;
  Future<void>? _activeSynchronization;
  Future<bool>? _starting;
  bool _synchronizationRequested = false;
  bool _started = false;

  bool get isStarted => _started;

  Future<bool> start() {
    if (_started) return Future<bool>.value(_isAuthorized());
    final starting = _starting;
    if (starting != null) return starting;
    if (!_isAuthorized()) return Future<bool>.value(false);
    final operation = _startAuthorized();
    _starting = operation;
    return operation.whenComplete(() {
      if (identical(_starting, operation)) _starting = null;
    });
  }

  Future<bool> _startAuthorized() async {
    if (!_isAuthorized()) return false;
    await engine.start();
    if (!_isAuthorized()) return false;
    _started = true;
    _localChangeSubscription = engine.localChanges.listen((_) {
      unawaited(synchronizeNow());
    });
    _connectivitySubscription = engine.connectivity.changes.listen((status) {
      if (status == ConnectivityStatus.online) unawaited(synchronizeNow());
    });
    _pollTimer = Timer.periodic(
      pollInterval,
      (_) => unawaited(synchronizeNow()),
    );
    unawaited(synchronizeNow());
    return true;
  }

  Future<bool> synchronizeNow() async {
    if (!_started || !_isAuthorized()) {
      await _pauseForAuthorizationLoss();
      return false;
    }
    final active = _activeSynchronization;
    if (active != null) {
      _synchronizationRequested = true;
      await active;
      return true;
    }
    final synchronization = _synchronize();
    _activeSynchronization = synchronization;
    await synchronization.whenComplete(() {
      if (identical(_activeSynchronization, synchronization)) {
        _activeSynchronization = null;
        if (_started && _synchronizationRequested && _isAuthorized()) {
          _synchronizationRequested = false;
          unawaited(synchronizeNow());
        }
      }
    });
    return true;
  }

  Future<void> _synchronize() async {
    if (!_isAuthorized()) {
      await _pauseForAuthorizationLoss();
      return;
    }
    final stopwatch = Stopwatch()..start();
    unawaited(AnalyticsService.instance.logSyncStarted());
    List<PreparedSyncUpload> batch = const [];
    try {
      _requireAuthorization();
      await initialHistorySync.prepareIfNeeded();
      _requireAuthorization();
      batch = await engine.prepareUploadBatch();
      if (batch.isNotEmpty) {
        _requireAuthorization();
        engine.status.value = SyncStatus.uploading;
        await backend.upload(batch);
        await localStore.markUploaded(batch);
        await engine.confirm(batch.map((item) => item.operation.operationId));
        initialHistorySync.recordUploaded(batch);
      }

      _requireAuthorization();
      engine.status.value = SyncStatus.downloading;
      final preferences = await SharedPreferences.getInstance();
      _requireAuthorization();
      final downloaded = await backend.download(
        SyncDownloadRequest(cursor: preferences.getString(cursorStorageKey)),
      );
      _requireAuthorization();
      await localStore.mergeRemoteChanges(downloaded.changes);
      if (downloaded.nextCursor != null) {
        await preferences.setString(cursorStorageKey, downloaded.nextCursor!);
      }
      engine.connectivity.update(ConnectivityStatus.online);
      await preferences.setString(
        lastSuccessfulSyncStorageKey,
        DateTime.now().toUtc().toIso8601String(),
      );
      await preferences.remove(lastErrorStorageKey);
      _retryTimer?.cancel();
      _retryTimer = null;
      _logger.log('Polling synchronization completed', {
        'uploaded': batch.length,
        'downloaded': downloaded.changes.length,
      });
      if ((await engine.queue.readAll()).isNotEmpty) {
        _synchronizationRequested = true;
      } else {
        await initialHistorySync.completeIfQueueEmpty();
      }
      engine.status.value = SyncStatus.completed;
      stopwatch.stop();
      unawaited(AnalyticsService.instance.logSyncCompleted(stopwatch.elapsed));
    } on _SyncAuthorizationRevoked {
      stopwatch.stop();
      await _pauseForAuthorizationLoss();
    } on SyncAuthenticationRequiredException catch (error) {
      stopwatch.stop();
      unawaited(AnalyticsService.instance.logSyncFailed('authentication'));
      engine.status.value = SyncStatus.waitingConnection;
      await _storeLastError(error);
      _logger.log('Synchronization waiting for authentication', {
        'error': error.toString(),
      });
    } catch (error) {
      stopwatch.stop();
      unawaited(AnalyticsService.instance.logSyncFailed(error.toString()));
      engine.connectivity.update(ConnectivityStatus.offline);
      for (final item in batch) {
        await engine.scheduleRetry(item.operation.operationId);
      }
      _logger.log('Polling synchronization failed', {
        'error': error.toString(),
      });
      await _storeLastError(error);
      _scheduleRetry(batch);
      engine.status.value = SyncStatus.error;
    }
  }

  Future<void> _storeLastError(Object error) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(lastErrorStorageKey, error.toString());
  }

  void _scheduleRetry(List<PreparedSyncUpload> batch) {
    if (_retryTimer != null) return;
    final retryCount = batch.fold<int>(
      0,
      (maximum, item) => item.operation.retryCount > maximum
          ? item.operation.retryCount
          : maximum,
    );
    final multiplier = 1 << retryCount.clamp(0, 6);
    final delay = Duration(seconds: 5 * multiplier);
    _retryTimer = Timer(delay, () {
      _retryTimer = null;
      unawaited(synchronizeNow());
    });
  }

  Future<void> dispose() async {
    final starting = _starting;
    if (starting != null) await starting;
    await pause();
    final activeSynchronization = _activeSynchronization;
    if (activeSynchronization != null) await activeSynchronization;
  }

  Future<void> pause() async {
    _started = false;
    _synchronizationRequested = false;
    _pollTimer?.cancel();
    _retryTimer?.cancel();
    await _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
    await _localChangeSubscription?.cancel();
    _localChangeSubscription = null;
  }

  Future<void> reuploadLocalData() async {
    if (!_started || !_isAuthorized()) return;
    await initialHistorySync.resetCurrentGroup();
    do {
      if (!_started || !_isAuthorized()) return;
      await synchronizeNow();
      if (engine.status.value == SyncStatus.error ||
          engine.status.value == SyncStatus.waitingConnection) {
        return;
      }
    } while ((await engine.queue.readAll()).isNotEmpty);
  }

  void _requireAuthorization() {
    if (!_isAuthorized()) throw const _SyncAuthorizationRevoked();
  }

  Future<void> _pauseForAuthorizationLoss() async {
    _synchronizationRequested = false;
    await pause();
    engine.status.value = SyncStatus.waitingConnection;
  }

  static bool _alwaysAuthorized() => true;
}

class _SyncAuthorizationRevoked implements Exception {
  const _SyncAuthorizationRevoked();
}
