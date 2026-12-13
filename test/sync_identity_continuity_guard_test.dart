import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/sync/sync_identity_continuity_guard.dart';

void main() {
  group('SyncIdentityContinuityGuard', () {
    test('blocks an absent session after a successful sync', () {
      expect(
        SyncIdentityContinuityGuard.evaluate(
          boundAuthUserId: null,
          currentAuthUserId: null,
          hasSuccessfulSync: true,
          hasStoredGroup: false,
        ),
        SyncIdentityContinuityIssue.previousSessionMissing,
      );
    });

    test('blocks an absent session when a bound auth identity is recorded', () {
      expect(
        SyncIdentityContinuityGuard.evaluate(
          boundAuthUserId: 'auth-user-1',
          currentAuthUserId: null,
          hasSuccessfulSync: false,
          hasStoredGroup: false,
        ),
        SyncIdentityContinuityIssue.previousSessionMissing,
      );
    });

    test('blocks a different authenticated identity', () {
      expect(
        SyncIdentityContinuityGuard.evaluate(
          boundAuthUserId: 'auth-user-1',
          currentAuthUserId: 'auth-user-2',
          hasSuccessfulSync: false,
          hasStoredGroup: false,
        ),
        SyncIdentityContinuityIssue.authenticatedUserChanged,
      );
    });

    test('allows a first anonymous identity with no prior sync evidence', () {
      expect(
        SyncIdentityContinuityGuard.evaluate(
          boundAuthUserId: null,
          currentAuthUserId: null,
          hasSuccessfulSync: false,
          hasStoredGroup: false,
        ),
        isNull,
      );
    });

    test('allows the same restored auth identity', () {
      expect(
        SyncIdentityContinuityGuard.evaluate(
          boundAuthUserId: 'auth-user-1',
          currentAuthUserId: 'auth-user-1',
          hasSuccessfulSync: true,
          hasStoredGroup: true,
        ),
        isNull,
      );
    });

    test('fingerprint correlates a UUID without storing the UUID itself', () {
      const uuid = '11111111-2222-4333-8444-555555555555';
      final fingerprint = SyncIdentityContinuityGuard.deviceUuidFingerprint(
        uuid,
      );

      expect(fingerprint, hasLength(16));
      expect(fingerprint, isNot(contains(uuid)));
      expect(
        fingerprint,
        SyncIdentityContinuityGuard.deviceUuidFingerprint(uuid.toUpperCase()),
      );
    });
  });
}
