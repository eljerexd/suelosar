import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/services/windows_update_models.dart';
import 'package:suelosar/widgets/windows_update_availability_dialog.dart';
import 'package:suelosar/widgets/windows_update_success_dialog.dart';
import 'package:suelosar/widgets/windows_update_status_popover.dart';

void main() {
  testWidgets('success dialog hides the installed version and continues', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showWindowsUpdateSuccessDialog(
                context,
                installedVersion: '1.7.0+20',
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('¡SuelosAR se actualizó!'), findsOneWidget);
    expect(
      find.text('La actualización se instaló correctamente'),
      findsOneWidget,
    );
    expect(find.textContaining(RegExp(r'\d+\.\d+\.\d+')), findsNothing);
    expect(
      find.byKey(const ValueKey('windows-update-success-version')),
      findsNothing,
    );
    final checkIcon = tester.widget<Icon>(
      find.byKey(const ValueKey('windows-update-success-icon')),
    );
    expect(checkIcon.icon, Icons.check_rounded);
    expect(find.byIcon(Icons.crop_square_rounded), findsNothing);
    expect(
      find.text('Ya tenés instalada la última versión de SuelosAR'),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('windows-update-success-continue')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(WindowsUpdateSuccessDialog), findsNothing);
  });

  testWidgets('success dialog never displays semantic or build numbers', (
    tester,
  ) async {
    for (final version in ['1.7.0+20', '1.7.0+21']) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WindowsUpdateSuccessDialog(installedVersion: version),
          ),
        ),
      );
      expect(find.textContaining(RegExp(r'\d+\.\d+\.\d+')), findsNothing);
      expect(find.textContaining(RegExp(r'\b\d+\b')), findsNothing);
    }
  });

  testWidgets(
    'availability dialog does not display version or build metadata',
    (tester) async {
      final release = WindowsReleaseInfo(
        tag: 'v1.8.0',
        version: SemanticVersion.tryParse('1.8.0+25')!,
        name: 'SuelosAR 1.8.0',
        description: 'Mejoras y correcciones.',
        publishedAt: DateTime.utc(2026, 11, 3),
        assets: const [],
        htmlUrl: Uri.parse('https://example.invalid/releases/v1.8.0'),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WindowsUpdateAvailabilityDialog(
              release: release,
              installedVersion: '1.7.0+21',
              verifiedCheck: null,
              isPreview: false,
              downloadUnavailableReason: null,
            ),
          ),
        ),
      );

      expect(find.text('Nueva actualización disponible'), findsOneWidget);
      expect(find.textContaining(RegExp(r'\d+\.\d+\.\d+')), findsNothing);
      expect(find.textContaining(RegExp(r'\b\d+\b')), findsNothing);
    },
  );

  testWidgets('download popup hides the full target build', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: WindowsUpdateStatusPopover(
            state: WindowsUpdatePopoverState.downloading,
            installedVersion: '1.7.0+21',
            downloadVersion: '1.8.0+25',
            reduceAnimations: true,
            onCheck: _noop,
          ),
        ),
      ),
    );

    expect(find.textContaining(RegExp(r'\d+\.\d+\.\d+')), findsNothing);
    expect(find.textContaining(RegExp(r'\b\d+\b')), findsNothing);
  });

  testWidgets('up-to-date popup hides installed build metadata', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: WindowsUpdateStatusPopover(
            state: WindowsUpdatePopoverState.upToDate,
            installedVersion: '1.7.0+21',
            reduceAnimations: true,
            onCheck: _noop,
          ),
        ),
      ),
    );
    expect(find.textContaining(RegExp(r'\d+\.\d+\.\d+')), findsNothing);
    expect(find.textContaining(RegExp(r'\b\d+\b')), findsNothing);
  });

  testWidgets('download failure sanitizes versions from its user message', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: WindowsUpdateStatusPopover(
            state: WindowsUpdatePopoverState.downloadFailed,
            installedVersion: '1.8.1+26',
            downloadVersion: '1.9.0+30',
            downloadErrorMessage: 'No se pudo verificar 1.9.0+30, build 30.',
            reduceAnimations: true,
            onCheck: _noop,
          ),
        ),
      ),
    );

    expect(
      find.text('No se pudo verificar esta versión, compilación actual.'),
      findsOneWidget,
    );
    expect(find.textContaining(RegExp(r'\d+\.\d+\.\d+')), findsNothing);
    expect(find.textContaining(RegExp(r'\b\d+\b')), findsNothing);
  });
}

void _noop() {}
