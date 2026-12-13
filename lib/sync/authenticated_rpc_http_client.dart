import 'dart:convert';

import 'package:http/http.dart' as http;

/// Prevents PostgREST RPCs from falling back to the project key as a Bearer.
/// Supabase Auth endpoints remain unaffected, including first-time anonymous
/// sign-in (whose resulting user JWT has the `authenticated` database role).
class AuthenticatedRpcHttpClient extends http.BaseClient {
  AuthenticatedRpcHttpClient(
    this._publishableKey, {
    http.Client? inner,
    DateTime Function()? clock,
  }) : _inner = inner ?? http.Client(),
       _clock = clock ?? DateTime.now;

  final String _publishableKey;
  final http.Client _inner;
  final DateTime Function() _clock;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (_isPostgrestRpc(request.url)) {
      final authorization = _header(request.headers, 'authorization');
      final token =
          authorization != null &&
              authorization.toLowerCase().startsWith('bearer ')
          ? authorization.substring(7).trim()
          : null;
      final snapshot = token == null || token == _publishableKey
          ? null
          : _claims(token);
      if (snapshot == null || !snapshot.isUsableAt(_clock())) {
        throw http.ClientException(
          'PostgREST RPC blocked: a current authenticated user session is required.',
          request.url,
        );
      }
    }
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();

  static bool _isPostgrestRpc(Uri uri) {
    final segments = uri.pathSegments;
    for (var index = 0; index + 2 < segments.length; index++) {
      if (segments[index] == 'rest' &&
          segments[index + 1] == 'v1' &&
          segments[index + 2] == 'rpc') {
        return true;
      }
    }
    return false;
  }

  static String? _header(Map<String, String> headers, String name) {
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == name) return entry.value;
    }
    return null;
  }

  static _RpcJwtClaims? _claims(String token) {
    final parts = token.split('.');
    if (parts.length != 3) return null;
    try {
      final claims = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      if (claims is! Map<String, dynamic>) return null;
      final rawExpiry = claims['exp'];
      final subject = claims['sub'];
      final expiry = rawExpiry is int
          ? rawExpiry
          : rawExpiry is num
          ? rawExpiry.toInt()
          : null;
      final role = claims['role'];
      if (role is! String ||
          subject is! String ||
          subject.isEmpty ||
          expiry == null) {
        return null;
      }
      return _RpcJwtClaims(
        role: role,
        subject: subject,
        expiresAtEpochSeconds: expiry,
      );
    } catch (_) {
      return null;
    }
  }
}

class _RpcJwtClaims {
  const _RpcJwtClaims({
    required this.role,
    required this.subject,
    required this.expiresAtEpochSeconds,
  });

  final String role;
  final String subject;
  final int expiresAtEpochSeconds;

  bool isUsableAt(DateTime now) =>
      role == 'authenticated' &&
      subject.isNotEmpty &&
      DateTime.fromMillisecondsSinceEpoch(expiresAtEpochSeconds * 1000)
          .isAfter(now.add(const Duration(seconds: 10)));
}
