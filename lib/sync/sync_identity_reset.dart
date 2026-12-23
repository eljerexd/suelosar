import 'package:shared_preferences/shared_preferences.dart';

import '../services/device_identity_service.dart';
import 'initial_history_sync.dart';
import 'sync_coordinator.dart';
import 'sync_identity_continuity_guard.dart';

/// Forgets a server identity whose session is gone for good, so the device can
/// be paired again. Markers, measurements, favorites and the pending queue stay.
///
/// The device UUID is replaced because the server keeps the old one bound to the
/// previous account and rejects it for any other.
abstract final class SyncIdentityReset {
  static Future<void> run() async {
    final preferences = await SharedPreferences.getInstance();
    await DeviceIdentityService.instance.regenerate();
    for (final key in const [
      SyncIdentityContinuityGuard.boundAuthUserIdStorageKey,
      SyncIdentityContinuityGuard.groupStorageKey,
      SyncCoordinator.lastSuccessfulSyncStorageKey,
      SyncCoordinator.lastErrorStorageKey,
      SyncCoordinator.cursorStorageKey,
      InitialHistorySync.completedGroupsStorageKey,
    ]) {
      await preferences.remove(key);
    }
  }
}
