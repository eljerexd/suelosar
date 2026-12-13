import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/gis/engine/gis_renderer_selection.dart';

void main() {
  group('GisRendererSelector', () {
    test('uses MapLibre on Windows when its Vulkan probe succeeds', () {
      var probes = 0;
      final selection = GisRendererSelector.select(
        requested: true,
        isWindows: true,
        isAndroid: false,
        probeVulkanContext: () => probes++,
      );

      expect(selection.kind, GisRendererKind.mapLibreNative);
      expect(selection.error, isNull);
      expect(probes, 1);
    });

    test('falls back to FlutterMap when Windows has no Vulkan context', () {
      final selection = GisRendererSelector.select(
        requested: true,
        isWindows: true,
        isAndroid: false,
        probeVulkanContext: () =>
            throw StateError('Bad state: vkCreateInstance failed.'),
      );

      expect(selection.kind, GisRendererKind.flutterMap);
      expect(selection.error, isA<StateError>());
      expect(selection.reason, contains('Vulkan'));
    });

    test('keeps Android on MapLibre without invoking the desktop probe', () {
      var probes = 0;
      final selection = GisRendererSelector.select(
        requested: true,
        isWindows: false,
        isAndroid: true,
        probeVulkanContext: () => probes++,
      );

      expect(selection.kind, GisRendererKind.mapLibreNative);
      expect(probes, 0);
    });

    test('uses FlutterMap when MapLibre is not enabled', () {
      var probes = 0;
      final selection = GisRendererSelector.select(
        requested: false,
        isWindows: true,
        isAndroid: false,
        probeVulkanContext: () => probes++,
      );

      expect(selection.kind, GisRendererKind.flutterMap);
      expect(probes, 0);
    });
  });
}
