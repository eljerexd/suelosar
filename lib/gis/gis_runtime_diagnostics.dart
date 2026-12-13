import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

/// Best-effort, secret-redacted diagnostics for GIS startup and renderer
/// selection. Logging failures never block map initialization.
abstract final class GisRuntimeDiagnostics {
  static Future<void> _writeQueue = Future<void>.value();
  static Future<PackageInfo?>? _packageInfo;
  static bool _loggingFailureReported = false;

  static Future<void> record({
    required String stage,
    required String renderer,
    Map<String, Object?> fields = const {},
    Object? error,
    StackTrace? stackTrace,
  }) {
    final next = _writeQueue.then((_) async {
      try {
        await _append(
          stage: stage,
          renderer: renderer,
          fields: fields,
          error: error,
          stackTrace: stackTrace,
        );
      } catch (loggingError) {
        if (!_loggingFailureReported) {
          _loggingFailureReported = true;
          debugPrint(
            'GIS diagnostics could not be persisted: '
            '${loggingError.runtimeType}',
          );
        }
      }
    });
    _writeQueue = next;
    return next;
  }

  static Future<void> _append({
    required String stage,
    required String renderer,
    required Map<String, Object?> fields,
    Object? error,
    StackTrace? stackTrace,
  }) async {
    final supportDirectory = await getApplicationSupportDirectory();
    final logDirectory = Directory(
      '${supportDirectory.path}${Platform.pathSeparator}logs',
    );
    await logDirectory.create(recursive: true);
    final packageInfo = await (_packageInfo ??= _readPackageInfo());
    final record = <String, Object?>{
      'atUtc': DateTime.now().toUtc().toIso8601String(),
      'version': packageInfo?.version ?? 'unknown',
      'buildNumber': packageInfo?.buildNumber ?? 'unknown',
      'platform': Platform.operatingSystem,
      'stage': stage,
      'renderer': renderer,
      ..._sanitize(fields) as Map<String, Object?>,
      if (error != null) 'errorType': error.runtimeType.toString(),
      if (error != null) 'error': _redact(error.toString()),
      if (stackTrace != null) 'stackTrace': _redact(stackTrace.toString()),
    };
    final file = File('${logDirectory.path}${Platform.pathSeparator}gis.jsonl');
    await file.writeAsString(
      '${jsonEncode(record)}\n',
      mode: FileMode.append,
      flush: true,
    );
  }

  static Future<PackageInfo?> _readPackageInfo() async {
    try {
      return await PackageInfo.fromPlatform();
    } catch (_) {
      return null;
    }
  }

  static String _redact(String value) {
    return value
        .replaceAll(
          RegExp(
            r'(access_token|refresh_token|authorization|api[_-]?key|password|secret)\s*[:=]\s*[^\s,;]+',
            caseSensitive: false,
          ),
          r'$1=[REDACTED]',
        )
        .replaceAll(
          RegExp(r'bearer\s+[a-z0-9._~+/-]+=*', caseSensitive: false),
          'Bearer [REDACTED]',
        );
  }

  static Object? _sanitize(Object? value) {
    if (value is String) return _redact(value);
    if (value is List) return value.map(_sanitize).toList(growable: false);
    if (value is Map) {
      return {
        for (final entry in value.entries)
          entry.key.toString(): _sanitize(entry.value),
      };
    }
    return value;
  }
}
