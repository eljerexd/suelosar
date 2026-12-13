import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/sync/authenticated_session_gate.dart';

void main() {
  const userId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  final now = DateTime.utc(2026, 11, 30);

  test('valid authenticated session is accepted without a refresh', () async {
    final session = _session(userId, now.add(const Duration(hours: 1)));
    var refreshCalls = 0;

    final result = await AuthenticatedSessionGate().ensureReady(
      readSession: () => session,
      readCurrentUserId: () => userId,
      refreshSession: () async {
        refreshCalls++;
      },
      now: now,
    );

    expect(result, same(session));
    expect(refreshCalls, 0);
  });

  test(
    'expired token waits for refresh and uses the refreshed session',
    () async {
      var session = _session(userId, now.subtract(const Duration(minutes: 1)));
      var refreshCalls = 0;

      final result = await AuthenticatedSessionGate().ensureReady(
        readSession: () => session,
        readCurrentUserId: () => userId,
        refreshSession: () async {
          refreshCalls++;
          session = _session(userId, now.add(const Duration(hours: 1)));
        },
        now: now,
      );

      expect(refreshCalls, 1);
      expect(result.isUsableAt(now), isTrue);
      expect(result.accessToken, session.accessToken);
    },
  );

  test('failed refresh stops before registration can be invoked', () async {
    final session = _session(userId, now.subtract(const Duration(minutes: 1)));
    var rpcCalls = 0;

    await expectLater(
      AuthenticatedSessionGate()
          .ensureReady(
            readSession: () => session,
            readCurrentUserId: () => userId,
            refreshSession: () =>
                Future<void>.error(StateError('refresh failed')),
            now: now,
          )
          .then((_) => rpcCalls++),
      throwsA(isA<AuthenticatedSessionException>()),
    );
    expect(rpcCalls, 0);
  });

  test('missing session stops without refresh or registration', () async {
    var refreshCalls = 0;
    var rpcCalls = 0;

    await expectLater(
      AuthenticatedSessionGate()
          .ensureReady(
            readSession: () => null,
            readCurrentUserId: () => null,
            refreshSession: () async {
              refreshCalls++;
            },
            now: now,
          )
          .then((_) => rpcCalls++),
      throwsA(isA<AuthenticatedSessionException>()),
    );

    expect(refreshCalls, 0);
    expect(rpcCalls, 0);
  });

  test('in-flight session recovery is awaited before registration', () async {
    final refreshCompleter = Completer<void>();
    var session = _session(userId, now.subtract(const Duration(minutes: 1)));
    var rpcReady = false;
    final ready = AuthenticatedSessionGate()
        .ensureReady(
          readSession: () => session,
          readCurrentUserId: () => userId,
          refreshSession: () => refreshCompleter.future,
          now: now,
        )
        .then((_) => rpcReady = true);

    await Future<void>.delayed(Duration.zero);
    expect(rpcReady, isFalse);

    session = _session(userId, now.add(const Duration(hours: 1)));
    refreshCompleter.complete();
    await ready;
    expect(rpcReady, isTrue);
  });

  test('identity change during refresh cancels registration', () async {
    var session = _session(userId, now.subtract(const Duration(minutes: 1)));
    var currentUserId = userId;
    var rpcCalls = 0;

    await expectLater(
      AuthenticatedSessionGate()
          .ensureReady(
            readSession: () => session,
            readCurrentUserId: () => currentUserId,
            refreshSession: () async {
              currentUserId = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
              session = _session(
                currentUserId,
                now.add(const Duration(hours: 1)),
              );
            },
            expectedUserId: userId,
            now: now,
          )
          .then((_) => rpcCalls++),
      throwsA(isA<AuthenticatedSessionException>()),
    );
    expect(rpcCalls, 0);
  });

  test(
    'anon database role is never accepted as an authenticated session',
    () async {
      final session = _session(
        userId,
        now.add(const Duration(hours: 1)),
        role: 'anon',
      );
      var rpcCalls = 0;

      await expectLater(
        AuthenticatedSessionGate()
            .ensureReady(
              readSession: () => session,
              readCurrentUserId: () => userId,
              refreshSession: () async {},
              now: now,
            )
            .then((_) => rpcCalls++),
        throwsA(isA<AuthenticatedSessionException>()),
      );
      expect(rpcCalls, 0);
    },
  );

  test('JWT subject must match the restored Supabase user', () async {
    final session = _session(
      userId,
      now.add(const Duration(hours: 1)),
      subject: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
    );
    var rpcCalls = 0;

    await expectLater(
      AuthenticatedSessionGate()
          .ensureReady(
            readSession: () => session,
            readCurrentUserId: () => userId,
            refreshSession: () async {},
            now: now,
          )
          .then((_) => rpcCalls++),
      throwsA(isA<AuthenticatedSessionException>()),
    );
    expect(rpcCalls, 0);
  });
}

AuthenticatedSessionSnapshot _session(
  String userId,
  DateTime expiresAt, {
  String role = 'authenticated',
  String? subject,
}) {
  final payload = base64Url
      .encode(
        utf8.encode(
          jsonEncode({
            'sub': subject ?? userId,
            'role': role,
            'exp': expiresAt.millisecondsSinceEpoch ~/ 1000,
          }),
        ),
      )
      .replaceAll('=', '');
  return AuthenticatedSessionSnapshot.fromJwt(
    userId: userId,
    accessToken: 'header.$payload.signature',
  )!;
}
