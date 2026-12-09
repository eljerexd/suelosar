import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'analytics_events.dart';
import 'analytics_service.dart';

final class WindowsInstallAnalyticsService
    with WidgetsBindingObserver
    implements AnalyticsService {
  WindowsInstallAnalyticsService({
    Future<SharedPreferences> Function()? preferencesFactory,
    http.Client? client,
    Random? random,
    DateTime Function()? clock,
    Uri? endpoint,
    this.requestTimeout = const Duration(seconds: 2),
  }) : _preferencesFactory =
           preferencesFactory ?? SharedPreferences.getInstance,
       _client = client ?? http.Client(),
       _random = random ?? Random.secure(),
       _clock = clock ?? DateTime.now,
       _endpoint = endpoint ?? defaultEndpoint;

  static final Uri defaultEndpoint = Uri.https(
    'web-suelos-ar.vercel.app',
    '/api/metrics/windows-active',
  );

  static const String _installationIdKey = 'windows_analytics.install_id';
  static const String _firstOpenSentKey = 'windows_analytics.first_open_sent';
  static const String _lastAppOpenDayKey = 'windows_analytics.last_open_day';
  static final RegExp _installationIdPattern = RegExp(
    r'^[1-9]\d{0,9}\.[1-9]\d{0,9}$',
  );

  final Future<SharedPreferences> Function() _preferencesFactory;
  final http.Client _client;
  final Random _random;
  final DateTime Function() _clock;
  final Uri _endpoint;
  final Duration requestTimeout;

  Future<void>? _openInFlight;
  Timer? _dailyOpenTimer;
  bool _observing = false;

  void start() {
    if (_observing) return;
    _observing = true;
    WidgetsBinding.instance.addObserver(this);
    _scheduleDailyOpen();
    unawaited(logAppOpen());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _scheduleDailyOpen();
      unawaited(logAppOpen());
    } else {
      _dailyOpenTimer?.cancel();
      _dailyOpenTimer = null;
    }
  }

  void stop() {
    if (!_observing) return;
    WidgetsBinding.instance.removeObserver(this);
    _dailyOpenTimer?.cancel();
    _dailyOpenTimer = null;
    _observing = false;
  }

  void _scheduleDailyOpen() {
    _dailyOpenTimer?.cancel();
    final now = _clock().toUtc();
    final nextUtcDay = DateTime.utc(now.year, now.month, now.day + 1);
    _dailyOpenTimer = Timer(nextUtcDay.difference(now), () {
      unawaited(logAppOpen());
      _scheduleDailyOpen();
    });
  }

  @override
  Future<void> logAppOpen() {
    final current = _openInFlight;
    if (current != null) return current;

    final operation = _recordOpen();
    _openInFlight = operation;
    return operation.whenComplete(() {
      if (identical(_openInFlight, operation)) _openInFlight = null;
    });
  }

  Future<void> _recordOpen() async {
    try {
      final preferences = await _preferencesFactory();
      final storedId = preferences.getString(_installationIdKey);
      final installationId = _isInstallationId(storedId)
          ? storedId!
          : _newInstallationId();

      if (storedId != installationId) {
        if (!await preferences.setString(_installationIdKey, installationId)) {
          return;
        }
        await preferences.remove(_firstOpenSentKey);
        await preferences.remove(_lastAppOpenDayKey);
      }

      final events = <String>[];
      if (!(preferences.getBool(_firstOpenSentKey) ?? false)) {
        events.add(AnalyticsEvents.windowsFirstOpen);
      }

      final day = _utcDay(_clock());
      if (preferences.getString(_lastAppOpenDayKey) != day) {
        events.add(AnalyticsEvents.appOpen);
      }
      if (events.isEmpty) return;

      final sent = await _send(installationId, events);
      if (!sent) return;

      if (events.contains(AnalyticsEvents.windowsFirstOpen)) {
        await preferences.setBool(_firstOpenSentKey, true);
      }
      if (events.contains(AnalyticsEvents.appOpen)) {
        await preferences.setString(_lastAppOpenDayKey, day);
      }
    } on Object {
      // Analytics failures must never affect the application workflow.
    }
  }

  Future<bool> _send(String installationId, List<String> events) async {
    final abort = Completer<void>();
    final request =
        http.AbortableRequest('POST', _endpoint, abortTrigger: abort.future)
          ..headers['Content-Type'] = 'application/json'
          ..body = jsonEncode(<String, Object>{
            'client_id': installationId,
            'events': events,
          });

    try {
      return await _client
          .send(request)
          .then((response) async {
            await response.stream.drain<void>();
            return response.statusCode >= 200 && response.statusCode < 300;
          })
          .timeout(
            requestTimeout,
            onTimeout: () {
              if (!abort.isCompleted) abort.complete();
              throw TimeoutException('Windows analytics request timed out');
            },
          );
    } on Object {
      if (!abort.isCompleted) abort.complete();
      return false;
    }
  }

  String _newInstallationId() =>
      '${_random.nextInt(0x7fffffff) + 1}.${_random.nextInt(0x7fffffff) + 1}';

  bool _isInstallationId(String? value) =>
      value != null && _installationIdPattern.hasMatch(value);

  String _utcDay(DateTime value) {
    final date = value.toUtc();
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  @override
  Future<void> logFavoriteAdded() async {}

  @override
  Future<void> logFeedbackOpened() async {}

  @override
  Future<void> logGpsEnabled() async {}

  @override
  Future<void> logMapOpened() async {}

  @override
  Future<void> logMarkerCreated() async {}

  @override
  Future<void> logMeasureArea() async {}

  @override
  Future<void> logMeasureDistance() async {}

  @override
  Future<void> logPdfOpened() async {}

  @override
  Future<void> logSearch() async {}

  @override
  Future<void> logSyncCompleted(Duration duration) async {}

  @override
  Future<void> logSyncFailed(String reason) async {}

  @override
  Future<void> logSyncStarted() async {}
}
