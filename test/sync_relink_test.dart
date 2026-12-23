import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suelosar/pairing/device_pairing_backend.dart';
import 'package:suelosar/pairing/device_pairing_models.dart';
import 'package:suelosar/screens/home_screen.dart';
import 'package:suelosar/screens/synchronization_screen.dart';
import 'package:suelosar/services/connectivity_service.dart';
import 'package:suelosar/services/device_identity_service.dart';
import 'package:suelosar/services/device_pairing_service.dart';
import 'package:suelosar/services/synchronization_service.dart';
import 'package:suelosar/sync/initial_history_sync.dart';
import 'package:suelosar/sync/persistent_sync_queue.dart';
import 'package:suelosar/sync/sync_coordinator.dart';
import 'package:suelosar/sync/sync_engine.dart';
import 'package:suelosar/sync/sync_identity_continuity_guard.dart';
import 'package:suelosar/sync/sync_identity_reset.dart';
import 'package:suelosar/sync/sync_logger.dart';

const _oldUuid = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

void main() {
  test('reset forgets the lost identity and keeps local data', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      DeviceIdentityService.storageKey: _oldUuid,
      SyncIdentityContinuityGuard.boundAuthUserIdStorageKey: 'old-user',
      SyncIdentityContinuityGuard.groupStorageKey: _oldUuid,
      SyncCoordinator.lastSuccessfulSyncStorageKey: '2026-12-04T12:36:00Z',
      SyncCoordinator.cursorStorageKey: '{}',
      InitialHistorySync.completedGroupsStorageKey: <String>[_oldUuid],
      'personal_markers_test': <String>['marker'],
    });

    await SyncIdentityReset.run();

    final preferences = await SharedPreferences.getInstance();
    expect(
      SyncIdentityContinuityGuard.evaluate(
        boundAuthUserId: preferences.getString(
          SyncIdentityContinuityGuard.boundAuthUserIdStorageKey,
        ),
        currentAuthUserId: null,
        hasSuccessfulSync:
            preferences.getString(
              SyncCoordinator.lastSuccessfulSyncStorageKey,
            ) !=
            null,
        hasStoredGroup:
            preferences.getString(
              SyncIdentityContinuityGuard.groupStorageKey,
            ) !=
            null,
      ),
      isNull,
    );
    expect(
      preferences.getString(DeviceIdentityService.storageKey),
      isNot(_oldUuid),
    );
    expect(
      preferences.getStringList(InitialHistorySync.completedGroupsStorageKey),
      isNull,
    );
    expect(preferences.getStringList('personal_markers_test'), ['marker']);
  });

  testWidgets('Home warns when the device has to be paired again', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final harness = _Harness(needsRelink: true);

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          deviceLinkedStatusLoader: () async => false,
          synchronizationService: harness.service,
        ),
      ),
    );
    await tester.pump();

    final badge = tester.widget<Badge>(
      find.byKey(const ValueKey('sync-alert-badge')),
    );
    expect(badge.isLabelVisible, isTrue);

    await tester.tap(find.byKey(const ValueKey('home-synchronization-status')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Se perdió la vinculación de este dispositivo'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(FilledButton, 'Agregar dispositivo'),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await harness.dispose();
  });

  testWidgets('Add device asks before replacing the lost identity', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1600);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final harness = _Harness(needsRelink: true);
    final pairing = DevicePairingService(
      backend: _FailingUntilRelinkBackend(harness),
      registrationLoader: () async => const PairingDeviceRegistration(
        deviceUuid: _oldUuid,
        deviceName: 'Android',
        platform: 'Android',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SynchronizationScreen(
          service: harness.service,
          pairingService: pairing,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final add = find.byKey(const ValueKey('add-device-button'));
    await tester.ensureVisible(add);

    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.text('¿Vincular de nuevo?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Cancelar'));
    await tester.pumpAndSettle();
    expect(harness.relinkCalls, 0);

    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Continuar'));
    await tester.pumpAndSettle();
    expect(harness.relinkCalls, 1);
    expect(find.text('Vincular este equipo'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    pairing.dispose();
    await harness.dispose();
  });
}

class _Harness {
  _Harness({required this.needsRelink}) {
    service = SynchronizationService(
      engine: engine,
      connectivity: connectivity,
      queue: queue,
      backendConfigured: () => true,
      needsRelink: () => needsRelink,
      relinkAction: () async {
        relinkCalls++;
        needsRelink = false;
        return true;
      },
      deviceDetailsLoader: () async =>
          const SynchronizationDeviceDetails.empty(),
    );
  }

  bool needsRelink;
  int relinkCalls = 0;
  final connectivity = ConnectivityService(
    initialStatus: ConnectivityStatus.online,
  );
  final queue = PersistentSyncQueue(storageKey: 'test.relink.queue');
  late final engine = SyncEngine(
    queue: queue,
    connectivity: connectivity,
    logger: SyncLogger(sink: (_) {}),
  );
  late final SynchronizationService service;

  Future<void> dispose() async {
    service.dispose();
    await engine.dispose();
    await connectivity.dispose();
  }
}

class _FailingUntilRelinkBackend implements DevicePairingBackend {
  _FailingUntilRelinkBackend(this.harness);

  final _Harness harness;

  @override
  bool get isConfigured => true;

  @override
  Future<PairingBootstrapResult> registerCurrentDevice(
    PairingDeviceRegistration registration,
  ) async {
    if (harness.needsRelink) {
      throw const DevicePairingException('Sesión perdida.');
    }
    final device = PairedDevice(
      deviceUuid: registration.deviceUuid,
      deviceName: registration.deviceName,
      platform: registration.platform,
      pairedAt: DateTime.utc(2026, 12, 22),
      isCurrentDevice: true,
    );
    return PairingBootstrapResult(
      group: SyncGroup(
        groupUuid: '99999999-9999-4999-8999-999999999999',
        ownerDeviceUuid: registration.deviceUuid,
        createdAt: DateTime.utc(2026, 12, 22),
      ),
      devices: [device],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
