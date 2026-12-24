import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suelosar/sync/auth_state_subscription.dart';
import 'package:suelosar/sync/sync_diagnostic_recorder.dart';

void main() {
  test('a failed session refresh is recorded instead of escaping', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final uncaught = <Object>[];
    final states = <String>[];

    await runZonedGuarded(() async {
      final changes = StreamController<String>.broadcast();
      final subscription = listenToAuthState(changes.stream, states.add);

      changes.addError(Exception('Failed host lookup'));
      changes.add('tokenRefreshed');
      await Future<void>.delayed(const Duration(milliseconds: 20));

      await subscription.cancel();
      await changes.close();
    }, (error, _) => uncaught.add(error));

    expect(uncaught, isEmpty);
    expect(states, ['tokenRefreshed']);
    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getString(SyncDiagnosticRecorder.storageKey),
      contains('auth_state_stream'),
    );
  });
}
