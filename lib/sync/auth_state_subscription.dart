import 'dart:async';

import 'sync_diagnostic_recorder.dart';

/// Listens for session changes without letting refresh failures escape.
///
/// The auth library reports a retryable failure, such as having no network, as a
/// stream error. A listener with no error handler turns it into an uncaught
/// error, which Crashlytics records as fatal.
StreamSubscription<T> listenToAuthState<T>(
  Stream<T> changes,
  void Function(T state) onState,
) => changes.listen(
  onState,
  onError: (Object error, StackTrace _) {
    unawaited(
      SyncDiagnosticRecorder.record(
        origin: 'SyncBootstrap',
        stage: 'auth_state_stream',
        outcome: 'failed',
        error: error,
      ),
    );
  },
);
