import 'dart:convert';

import 'package:crypto/crypto.dart';

enum SyncIdentityContinuityIssue {
  previousSessionMissing,
  authenticatedUserChanged,
}

/// Fails closed when local evidence says this device already had a server
/// identity, preventing a fresh anonymous account from reusing its device UUID.
abstract final class SyncIdentityContinuityGuard {
  static const String boundAuthUserIdStorageKey = 'sync.bound_auth_user_id';
  static const String groupStorageKey = 'sync.group_uuid';

  static SyncIdentityContinuityIssue? evaluate({
    required String? boundAuthUserId,
    required String? currentAuthUserId,
    required bool hasSuccessfulSync,
    required bool hasStoredGroup,
  }) {
    final boundId = boundAuthUserId?.trim();
    final currentId = currentAuthUserId?.trim();
    final hasBoundIdentity = boundId?.isNotEmpty == true;

    if (hasBoundIdentity &&
        currentId?.isNotEmpty == true &&
        boundId != currentId) {
      return SyncIdentityContinuityIssue.authenticatedUserChanged;
    }
    if (currentId?.isNotEmpty != true &&
        (hasBoundIdentity || hasSuccessfulSync || hasStoredGroup)) {
      return SyncIdentityContinuityIssue.previousSessionMissing;
    }
    return null;
  }

  static String deviceUuidFingerprint(String deviceUuid) => sha256
      .convert(utf8.encode(deviceUuid.trim().toLowerCase()))
      .toString()
      .substring(0, 16);
}
