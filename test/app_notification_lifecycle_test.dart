import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/widgets/app_notification.dart';

void main() {
  testWidgets('notification completes when its overlay is disposed', (
    tester,
  ) async {
    addTearDown(AppNotification.dismiss);
    late BuildContext notificationContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            notificationContext = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );

    final completion = AppNotification.show(
      notificationContext,
      message: 'Aviso temporal',
    );
    var completed = false;
    completion.then((_) => completed = true);
    await tester.pump();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    expect(completed, isTrue);
  });

  testWidgets('en una ventana ancha el aviso queda centrado abajo', (
    tester,
  ) async {
    addTearDown(AppNotification.dismiss);
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late BuildContext notificationContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            notificationContext = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );

    unawaited(
      AppNotification.show(notificationContext, message: 'Aviso centrado'),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final icon = tester.getRect(find.byType(Icon));
    final text = tester.getRect(find.text('Aviso centrado'));
    expect((icon.left + text.right) / 2, closeTo(700, 2));
  });
}
