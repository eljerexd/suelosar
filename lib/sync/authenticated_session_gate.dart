import 'dart:convert';

class AuthenticatedSessionSnapshot {
  const AuthenticatedSessionSnapshot({
    required this.userId,
    required this.subject,
    required this.accessToken,
    required this.role,
    required this.expiresAtEpochSeconds,
  });

  final String userId;
  final String subject;
  final String accessToken;
  final String? role;
  final int? expiresAtEpochSeconds;

  bool isUsableAt(DateTime now) {
    final expiry = expiresAtEpochSeconds;
    return userId.isNotEmpty &&
        subject == userId &&
        accessToken.isNotEmpty &&
        role == 'authenticated' &&
        expiry != null &&
        DateTime.fromMillisecondsSinceEpoch(expiry * 1000)
            .isAfter(now.add(const Duration(seconds: 10)));
  }

  static AuthenticatedSessionSnapshot? fromJwt({
    required String userId,
    required String accessToken,
  }) {
    final parts = accessToken.split('.');
    if (parts.length != 3) return null;
    try {
      final normalized = base64Url.normalize(parts[1]);
      final claims = jsonDecode(utf8.decode(base64Url.decode(normalized)));
      if (claims is! Map<String, dynamic>) return null;
      final rawExpiry = claims['exp'];
      final subject = claims['sub'];
      final expiry = rawExpiry is int
          ? rawExpiry
          : rawExpiry is num
          ? rawExpiry.toInt()
          : null;
      if (subject is! String || subject.isEmpty) return null;
      return AuthenticatedSessionSnapshot(
        userId: userId,
        subject: subject,
        accessToken: accessToken,
        role: claims['role'] is String ? claims['role'] as String : null,
        expiresAtEpochSeconds: expiry,
      );
    } catch (_) {
      return null;
    }
  }
}

class AuthenticatedSessionException implements Exception {
  const AuthenticatedSessionException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Resolves the current session after Flutter's initial local restoration and
/// awaits GoTrue's single-flight refresh when that session is expired or near
/// expiry. It fails closed if the session or identity changes at any point.
class AuthenticatedSessionGate {
  Future<AuthenticatedSessionSnapshot> ensureReady({
    required AuthenticatedSessionSnapshot? Function() readSession,
    required String? Function() readCurrentUserId,
    required Future<void> Function() refreshSession,
    String? expectedUserId,
    DateTime? now,
  }) async {
    var session = readSession();
    if (session == null) {
      throw const AuthenticatedSessionException(
        'No hay una sesión restaurada de Supabase.',
      );
    }

    final expected = expectedUserId ?? session.userId;
    _validateIdentity(session, expected, readCurrentUserId);
    final clock = now ?? DateTime.now();
    if (!session.isUsableAt(clock)) {
      if (session.role != 'authenticated' ||
          session.expiresAtEpochSeconds == null) {
        throw const AuthenticatedSessionException(
          'La sesión no contiene un token de usuario válido.',
        );
      }
      try {
        // GoTrue 2.26 deduplicates refreshes by refresh-token value, so this
        // also waits for an SDK recovery already in flight after initialize().
        await refreshSession();
      } catch (_) {
        throw const AuthenticatedSessionException(
          'No se pudo renovar la sesión de Supabase; el registro fue bloqueado.',
        );
      }
      session = readSession();
      if (session == null) {
        throw const AuthenticatedSessionException(
          'La sesión desapareció durante la renovación; el registro fue bloqueado.',
        );
      }
      _validateIdentity(session, expected, readCurrentUserId);
    }

    if (!session.isUsableAt(now ?? DateTime.now())) {
      throw const AuthenticatedSessionException(
        'Supabase no entregó una sesión vigente con rol authenticated.',
      );
    }
    return session;
  }

  static void _validateIdentity(
    AuthenticatedSessionSnapshot session,
    String expectedUserId,
    String? Function() readCurrentUserId,
  ) {
    if (session.userId != expectedUserId ||
        readCurrentUserId() != expectedUserId) {
      throw const AuthenticatedSessionException(
        'La identidad de Supabase cambió durante la inicialización.',
      );
    }
  }
}
