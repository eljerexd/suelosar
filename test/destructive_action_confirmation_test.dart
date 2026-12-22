import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suelosar/services/settings_service.dart';
import 'package:suelosar/widgets/destructive_action_confirmation.dart';

void main() {
  testWidgets('alwaysConfirm pregunta aunque la confirmación esté apagada', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await SettingsService.instance.setConfirmBeforeDeleting(false);
    addTearDown(() => SettingsService.instance.setConfirmBeforeDeleting(true));
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (value) {
            context = value;
            return const SizedBox();
          },
        ),
      ),
    );

    expect(
      await confirmDestructiveAction(context, title: 'T', message: 'M'),
      isTrue,
    );
    expect(find.text('Cancelar'), findsNothing);

    final answer = confirmDestructiveAction(
      context,
      title: 'T',
      message: 'M',
      alwaysConfirm: true,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(await answer, isFalse);
  });
}
