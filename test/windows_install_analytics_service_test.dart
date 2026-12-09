import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suelosar/analytics/analytics_events.dart';
import 'package:suelosar/analytics/windows_install_analytics_service.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test(
    'first launch persists a random install ID and sends only open events',
    () async {
      final bodies = <Map<String, dynamic>>[];
      final client = MockClient((request) async {
        bodies.add(jsonDecode(request.body));
        return http.Response('', 204);
      });
      final service = WindowsInstallAnalyticsService(
        client: client,
        clock: () => DateTime.utc(2026, 12, 9, 12),
      );

      await service.logAppOpen();
      await WindowsInstallAnalyticsService(
        client: client,
        clock: () => DateTime.utc(2026, 12, 9, 12),
      ).logAppOpen();

      final preferences = await SharedPreferences.getInstance();
      final installationId = preferences.getString(
        'windows_analytics.install_id',
      );
      expect(installationId, matches(RegExp(r'^[1-9]\d{0,9}\.[1-9]\d{0,9}$')));
      expect(bodies, hasLength(1));
      expect(bodies.single.keys.toSet(), <String>{'client_id', 'events'});
      expect(bodies.single['events'], <String>[
        AnalyticsEvents.windowsFirstOpen,
        AnalyticsEvents.appOpen,
      ]);
      expect(preferences.getBool('windows_analytics.first_open_sent'), isTrue);
      expect(
        preferences.getString('windows_analytics.last_open_day'),
        '2026-12-09',
      );
    },
  );

  test(
    'app_open is sent at most once per UTC day and resumes on a later day',
    () async {
      final bodies = <Map<String, dynamic>>[];
      var now = DateTime.utc(2026, 12, 9, 23, 59);
      final service = WindowsInstallAnalyticsService(
        client: MockClient((request) async {
          bodies.add(jsonDecode(request.body));
          return http.Response('', 204);
        }),
        clock: () => now,
      );

      await service.logAppOpen();
      await service.logAppOpen();
      now = DateTime.utc(2026, 12, 10, 0, 1);
      await service.logAppOpen();

      expect(bodies, hasLength(2));
      expect(bodies[0]['events'], <String>[
        AnalyticsEvents.windowsFirstOpen,
        AnalyticsEvents.appOpen,
      ]);
      expect(bodies[1]['events'], <String>[AnalyticsEvents.appOpen]);
    },
  );

  test('failed request remains eligible for retry on a later start', () async {
    var attempt = 0;
    final service = WindowsInstallAnalyticsService(
      client: MockClient((_) async {
        attempt++;
        return http.Response('', attempt == 1 ? 503 : 204);
      }),
      clock: () => DateTime.utc(2026, 12, 9),
    );

    await service.logAppOpen();
    var preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('windows_analytics.first_open_sent'), isNull);
    expect(preferences.getString('windows_analytics.last_open_day'), isNull);

    await service.logAppOpen();
    preferences = await SharedPreferences.getInstance();
    expect(attempt, 2);
    expect(preferences.getBool('windows_analytics.first_open_sent'), isTrue);
    expect(
      preferences.getString('windows_analytics.last_open_day'),
      '2026-12-09',
    );
  });

  test('concurrent lifecycle callbacks share one request', () async {
    var attempts = 0;
    final service = WindowsInstallAnalyticsService(
      client: MockClient((_) async {
        attempts++;
        await Future<void>.delayed(const Duration(milliseconds: 5));
        return http.Response('', 204);
      }),
      clock: () => DateTime.utc(2026, 12, 9),
    );

    await Future.wait(<Future<void>>[
      service.logAppOpen(),
      service.logAppOpen(),
    ]);

    expect(attempts, 1);
  });

  test(
    'timed out requests are aborted and remain eligible for retry',
    () async {
      final response = Completer<http.Response>();
      final service = WindowsInstallAnalyticsService(
        client: MockClient((_) => response.future),
        clock: () => DateTime.utc(2026, 12, 9),
        requestTimeout: const Duration(milliseconds: 10),
      );

      await service.logAppOpen().timeout(const Duration(seconds: 1));
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getBool('windows_analytics.first_open_sent'), isNull);
      expect(preferences.getString('windows_analytics.last_open_day'), isNull);
      response.complete(http.Response('', 204));
    },
  );

  test(
    'a stalled response body is also covered by the request timeout',
    () async {
      final client = _StalledBodyClient();
      final service = WindowsInstallAnalyticsService(
        client: client,
        clock: () => DateTime.utc(2026, 12, 9),
        requestTimeout: const Duration(milliseconds: 10),
      );

      await service.logAppOpen().timeout(const Duration(seconds: 1));
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getBool('windows_analytics.first_open_sent'), isNull);
      expect(preferences.getString('windows_analytics.last_open_day'), isNull);
      await client.closeBody();
    },
  );
}

final class _StalledBodyClient extends http.BaseClient {
  final StreamController<List<int>> _body = StreamController<List<int>>();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(_body.stream, 204);

  Future<void> closeBody() => _body.close();
}
