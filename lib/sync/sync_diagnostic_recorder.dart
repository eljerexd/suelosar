import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'sync_identity_continuity_guard.dart';
import 'sync_logger.dart';

abstract final class SyncDiagnosticRecorder {
  static const storageKey = 'sync.bootstrap.last_diagnostic';
  static int _runSequence = 0;
  static String? _correlationId;
  static String Function()? _authStateReader;
  static String? Function()? _deviceUuidReader;

  static String? get correlationId => _correlationId;

  static void beginRun({
    required String Function() authStateReader,
    required String? Function() deviceUuidReader,
  }) {
    _runSequence++;
    _correlationId =
        '${DateTime.now().toUtc().microsecondsSinceEpoch}-$_runSequence';
    _authStateReader = authStateReader;
    _deviceUuidReader = deviceUuidReader;
  }

  static Future<void> record({
    required String origin,
    required String stage,
    required String outcome,
    Object? error,
    String? code,
    String? errorCategory,
    Object? details,
    Object? hint,
  }) async {
    final safeError = error == null ? null : sanitize(error.toString());
    final deviceUuid = _readDeviceUuid();
    final diagnostic = <String, Object?>{
      'recorded_at': DateTime.now().toUtc().toIso8601String(),
      'correlation_id': ?_correlationId,
      'origin': origin,
      'stage': stage,
      'outcome': outcome,
      'error_category': ?errorCategory,
      'auth_state': _readAuthState(),
      'device_uuid_fingerprint': ?(deviceUuid == null
          ? null
          : SyncIdentityContinuityGuard.deviceUuidFingerprint(deviceUuid)),
      'code': ?(code == null ? null : sanitize(code)),
      'message': ?safeError,
      'details': ?(details == null ? null : sanitize(details.toString())),
      'hint': ?(hint == null ? null : sanitize(hint.toString())),
    };

    SyncLogger.instance.log('Sync startup diagnostic', diagnostic);
    try {
      final preferences = await SharedPreferences.getInstance();
      final previous = _readHistory(preferences.getString(storageKey));
      previous.add(diagnostic);
      if (previous.length > 32) {
        previous.removeRange(0, previous.length - 32);
      }
      await preferences.setString(storageKey, jsonEncode(previous));
    } catch (_) {
      // Diagnostic recording must never affect startup behavior.
    }
  }

  static String _readAuthState() {
    try {
      return _authStateReader?.call() ?? 'unknown';
    } catch (_) {
      return 'unavailable';
    }
  }

  static String? _readDeviceUuid() {
    try {
      final value = _deviceUuidReader?.call()?.trim();
      return value == null || value.isEmpty ? null : value;
    } catch (_) {
      return null;
    }
  }

  static List<Map<String, Object?>> _readHistory(String? stored) {
    if (stored == null || stored.isEmpty) return <Map<String, Object?>>[];
    try {
      final decoded = jsonDecode(stored);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((event) => Map<String, Object?>.from(event))
            .toList();
      }
      if (decoded is Map) {
        return <Map<String, Object?>>[Map<String, Object?>.from(decoded)];
      }
    } catch (_) {
      return <Map<String, Object?>>[];
    }
    return <Map<String, Object?>>[];
  }

  static String sanitize(String value) {
    var result = value;
    result = result.replaceAll(
      RegExp(r'\beyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\b'),
      '[REDACTED_JWT]',
    );
    result = result.replaceAll(
      RegExp(r'bearer\s+[A-Za-z0-9._~+/=-]+', caseSensitive: false),
      'Bearer [REDACTED]',
    );
    result = result.replaceAll(
      RegExp(r'\bsb_(?:publishable|secret)_[A-Za-z0-9_-]+\b'),
      '[REDACTED_SUPABASE_KEY]',
    );
    result = result.replaceAllMapped(
      RegExp(
        r'(access[_-]?token|refresh[_-]?token|api[_-]?key|password|authorization)\s*[:=]\s*[^,\s;]+',
        caseSensitive: false,
      ),
      (match) => '${match[1]}=[REDACTED]',
    );
    result = result.replaceAll(
      RegExp(
        r'\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\b',
      ),
      '[REDACTED_UUID]',
    );
    result = result.replaceAll(
      RegExp(
        r'\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b',
        caseSensitive: false,
      ),
      '[REDACTED_EMAIL]',
    );
    result = result.replaceAll(
      RegExp(r'https?://[^\s\]\[),;]+', caseSensitive: false),
      '[REDACTED_URL]',
    );
    if (result.length > 1200) result = '${result.substring(0, 1200)}…';
    return result;
  }
}
