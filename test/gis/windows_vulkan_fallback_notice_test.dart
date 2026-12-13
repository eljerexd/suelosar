import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suelosar/gis/windows_vulkan_fallback_notice.dart';

void main() {
  setUp(WindowsVulkanFallbackNotice.resetForTests);

  testWidgets('Windows Vulkan available does not read or write preference', (
    tester,
  ) async {
    final store = _MemoryNoticePreferences();
    await _triggerNotice(
      tester,
      store: store,
      isWindows: true,
      vulkanUnavailable: false,
    );

    expect(find.text('Compatibilidad gráfica'), findsNothing);
    expect(store.readCount, 0);
    expect(store.acknowledgeCount, 0);
  });

  testWidgets('Android never reads preference or shows the notice', (
    tester,
  ) async {
    final store = _MemoryNoticePreferences();
    await _triggerNotice(
      tester,
      store: store,
      isWindows: false,
      vulkanUnavailable: true,
    );

    expect(find.text('Compatibilidad gráfica'), findsNothing);
    expect(store.readCount, 0);
    expect(store.acknowledgeCount, 0);
  });

  testWidgets('non-Vulkan MapLibre errors do not show the notice', (
    tester,
  ) async {
    final store = _MemoryNoticePreferences();
    await _triggerNotice(
      tester,
      store: store,
      isWindows: true,
      vulkanUnavailable: false,
    );

    expect(find.text('Compatibilidad gráfica'), findsNothing);
    expect(store.readCount, 0);
  });

  testWidgets('notice waits until FlutterMap is ready', (tester) async {
    final store = _MemoryNoticePreferences();
    await _triggerNotice(
      tester,
      store: store,
      isWindows: true,
      vulkanUnavailable: true,
      fallbackReady: false,
    );

    expect(find.text('Compatibilidad gráfica'), findsNothing);
    expect(store.readCount, 0);
  });

  testWidgets('shows exact informational copy and persists Entendido', (
    tester,
  ) async {
    final store = _MemoryNoticePreferences();
    await _triggerNotice(
      tester,
      store: store,
      isWindows: true,
      vulkanUnavailable: true,
    );

    expect(find.text('Compatibilidad gráfica'), findsOneWidget);
    expect(
      find.text(
        'Tu equipo no pudo inicializar Vulkan. Para que puedas seguir '
        'utilizando SuelosAR, cambiamos automáticamente al motor gráfico '
        'alternativo.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('SuelosAR adaptó automáticamente el motor de mapas.'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Los mapas podrían tardar más en cargar o tener menor fluidez.',
      ),
      findsOneWidget,
    );
    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.text('Entendido'), findsOneWidget);
    expect(store.acknowledgeCount, 0);

    await tester.tap(find.text('Entendido'));
    await tester.pumpAndSettle();

    expect(store.acknowledgeCount, 1);
    expect(store.acknowledged, isTrue);
    expect(find.text('Compatibilidad gráfica'), findsNothing);
  });

  testWidgets('confirmed notice stays dismissed after simulated restart', (
    tester,
  ) async {
    final store = _MemoryNoticePreferences();
    await _triggerNotice(
      tester,
      store: store,
      isWindows: true,
      vulkanUnavailable: true,
    );
    await tester.tap(find.text('Entendido'));
    await tester.pumpAndSettle();
    expect(store.acknowledged, isTrue);

    WindowsVulkanFallbackNotice.resetForTests();
    await _triggerNotice(
      tester,
      store: store,
      isWindows: true,
      vulkanUnavailable: true,
    );

    expect(find.text('Compatibilidad gráfica'), findsNothing);
    expect(store.readCount, 2);
    expect(store.acknowledgeCount, 1);
  });

  test('production preference uses a stable persistent Windows key', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    const store = SharedPreferencesWindowsVulkanFallbackNoticePreferences();

    expect(await store.isAcknowledged(), isFalse);
    expect(await store.acknowledge(), isTrue);

    final persisted = await SharedPreferences.getInstance();
    expect(
      persisted.getBool(
        SharedPreferencesWindowsVulkanFallbackNoticePreferences.preferenceKey,
      ),
      isTrue,
    );
    expect(
      SharedPreferencesWindowsVulkanFallbackNoticePreferences.preferenceKey,
      'windows_vulkan_fallback_notice_acknowledged',
    );
  });

  testWidgets('does not duplicate the modal during one process', (
    tester,
  ) async {
    final store = _MemoryNoticePreferences();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () {
              unawaited(
                WindowsVulkanFallbackNotice.showIfEligible(
                  context: context,
                  isWindows: true,
                  vulkanUnavailable: true,
                  fallbackReady: true,
                  preferences: store,
                ),
              );
              unawaited(
                WindowsVulkanFallbackNotice.showIfEligible(
                  context: context,
                  isWindows: true,
                  vulkanUnavailable: true,
                  fallbackReady: true,
                  preferences: store,
                ),
              );
            },
            child: const Text('Abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();

    expect(find.text('Compatibilidad gráfica'), findsOneWidget);
    expect(store.readCount, 1);
  });

  testWidgets('desktop dialog stays within the 560 px width target', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = _MemoryNoticePreferences();

    await _triggerNotice(
      tester,
      store: store,
      isWindows: true,
      vulkanUnavailable: true,
    );

    final rect = tester.getRect(_dialogPanelFinder);
    expect(rect.width, lessThanOrEqualTo(560));
    expect(rect.height, lessThan(400));
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(1440));
  });

  testWidgets('dialog adapts without overflow in a narrow window', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = _MemoryNoticePreferences();

    await _triggerNotice(
      tester,
      store: store,
      isWindows: true,
      vulkanUnavailable: true,
    );

    final rect = tester.getRect(_dialogPanelFinder);
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(360));
    expect(find.text('Entendido'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed persistence does not confirm or dismiss the notice', (
    tester,
  ) async {
    final store = _MemoryNoticePreferences(acknowledgeResult: false);
    await _triggerNotice(
      tester,
      store: store,
      isWindows: true,
      vulkanUnavailable: true,
    );

    await tester.tap(find.text('Entendido'));
    await tester.pumpAndSettle();
    expect(store.acknowledged, isFalse);
    expect(find.text('Compatibilidad gráfica'), findsOneWidget);

    WindowsVulkanFallbackNotice.resetForTests();
    await tester.pumpWidget(const SizedBox.shrink());
    await _triggerNotice(
      tester,
      store: store,
      isWindows: true,
      vulkanUnavailable: true,
    );
    expect(find.text('Compatibilidad gráfica'), findsOneWidget);
  });
}

Finder get _dialogPanelFinder => find.descendant(
  of: find.byType(Dialog),
  matching: find.byWidgetPredicate(
    (widget) => widget is Material && widget.type == MaterialType.card,
  ),
);

Future<void> _triggerNotice(
  WidgetTester tester, {
  required _MemoryNoticePreferences store,
  required bool isWindows,
  required bool vulkanUnavailable,
  bool fallbackReady = true,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => unawaited(
            WindowsVulkanFallbackNotice.showIfEligible(
              context: context,
              isWindows: isWindows,
              vulkanUnavailable: vulkanUnavailable,
              fallbackReady: fallbackReady,
              preferences: store,
            ),
          ),
          child: const Text('Abrir'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
}

class _MemoryNoticePreferences
    implements WindowsVulkanFallbackNoticePreferences {
  _MemoryNoticePreferences({this.acknowledgeResult = true});

  final bool acknowledgeResult;
  bool acknowledged = false;
  int readCount = 0;
  int acknowledgeCount = 0;

  @override
  Future<bool> isAcknowledged() async {
    readCount++;
    return acknowledged;
  }

  @override
  Future<bool> acknowledge() async {
    acknowledgeCount++;
    if (acknowledgeResult) acknowledged = true;
    return acknowledgeResult;
  }
}
