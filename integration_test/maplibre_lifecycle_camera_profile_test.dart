import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:maplibre/maplibre.dart' as ml;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suelosar/constants/asset_paths.dart';
import 'package:suelosar/gis/engine/maplibre_engine.dart';
import 'package:suelosar/gis/gis_map_occlusion_observer.dart';
import 'package:suelosar/gis/gis_map_screen.dart';
import 'package:suelosar/gis/gis_repository.dart';
import 'package:suelosar/screens/pdf_viewer_screen.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('PDF route restores MapLibre references and profiles camera', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final repository = PmTilesGisRepository.fromAsset(
      assetPath: AssetPaths.gisPmTiles,
      versionAssetPath: AssetPaths.gisPmTilesVersion,
      layerName: AssetPaths.gisLayerName,
    );
    final engine = MapLibreEngine();
    final navigatorKey = GlobalKey<NavigatorState>();
    addTearDown(repository.close);

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        navigatorObservers: [GisMapOcclusionObserver.instance],
        home: GisMapScreen(repository: repository, engine: engine),
      ),
    );
    // Arranque en frío: en el emulador Android MapLibre tarda más de los 10 s
    // del valor por defecto. Se da hasta 60 s; las aserciones posteriores no
    // cambian.
    await _waitUntil(
      tester,
      () =>
          engine.debugReferenceBasemapLoaded &&
          engine.debugReferenceLabelSpritesReady &&
          engine.debugNativeAnnotationLayersReady,
      attempts: 1200,
    );
    final initialSymbols = await _waitForSymbols(tester, engine);
    expect(initialSymbols, greaterThan(0));
    final initialCamera = engine.camera;
    final map = find.byType(ml.MapLibreMap);
    final cameraWithSoil = await _profileCameraSequence(
      tester,
      engine,
      map,
      phase: 'soil-enabled',
    );

    await _moveToAndWaitForIdle(
      tester,
      engine,
      initialCamera.center,
      initialCamera.zoom,
    );
    engine.setSoilPolygonsVisible(false);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await tester.pump();
    final cameraWithoutSoil = await _profileCameraSequence(
      tester,
      engine,
      map,
      phase: 'soil-hidden',
    );
    engine.setSoilPolygonsVisible(true);
    await tester.pump();
    await _moveToAndWaitForIdle(
      tester,
      engine,
      initialCamera.center,
      initialCamera.zoom,
    );
    final screenState = tester.state(find.byType(GisMapScreen)) as dynamic;
    final pdfPage = find.byType(PdfViewerScreen);
    final routeCycles = <Map<String, Object?>>[];
    const pdfCameras = <({LatLng center, double zoom})>[
      (center: LatLng(-34.6037, -58.3816), zoom: 8),
      (center: LatLng(-37.8469, -58.2556), zoom: 9),
      (center: LatLng(-36.7797, -59.8585), zoom: 10),
      (center: LatLng(-38.0055, -57.5426), zoom: 11),
      (center: LatLng(-31.4201, -64.1888), zoom: 8.5),
    ];
    const pdfAssets = [
      'assets/pdfs/Balcarce.pdf',
      'assets/pdfs/Azul.pdf',
      'assets/pdfs/Olavarría.pdf',
      'assets/pdfs/Barker.pdf',
      'assets/pdfs/Bella_Vista.pdf',
    ];
    for (var index = 0; index < pdfAssets.length; index++) {
      final targetCamera = pdfCameras[index];
      await _moveToAndWaitForIdle(
        tester,
        engine,
        targetCamera.center,
        targetCamera.zoom,
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
      await tester.pump();
      final symbolsBeforePdf = await _waitForSymbols(tester, engine);
      expect(engine.debugCityLabelLayerVisible, isTrue);
      final cameraBeforePdf = engine.camera;
      final renderResumeCountBeforePdf = engine.debugRenderResumeCount;
      final pushed = navigatorKey.currentState!.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => PdfViewerScreen(
            title: 'QA ${index + 1}',
            assetPath: pdfAssets[index],
          ),
        ),
      );
      await _waitUntil(tester, () => pdfPage.evaluate().isNotEmpty);
      expect(screenState.mapVisualsPaused, isTrue);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 350)),
      );
      await tester.pump();
      navigatorKey.currentState!.pop();
      await pushed;
      await _waitUntil(tester, () => !screenState.mapVisualsPaused);
      await _waitUntil(tester, () => engine.debugCityLabelLayerVisible);
      await _waitUntil(
        tester,
        () => engine.debugRenderResumeCount > renderResumeCountBeforePdf,
      );
      expect(engine.debugReferenceBasemapLoaded, isTrue);
      expect(engine.debugCitySourcePresent, isTrue);
      expect(engine.debugStyleLoadCount, 1);
      // Conjunto exacto de capas de anotación que registra MapLibreEngine:
      // 8 de ciudades, 4 de departamentos, 2 de ubicación actual y 2 de
      // marcadores personales (16). El recuento antiguo (12) no incluía las
      // de ubicación y marcadores personales, que la app agrega siempre.
      expect(
        engine.debugNativeAnnotationLayerIds,
        unorderedEquals({
          'suelosar-city-dots',
          'suelosar-city-secondary-dots',
          'suelosar-city-dots-zoom-95',
          'suelosar-city-dots-zoom-115',
          'suelosar-city-labels',
          'suelosar-city-secondary-labels',
          'suelosar-city-labels-zoom-95',
          'suelosar-city-labels-zoom-115',
          'suelosar-department-labels',
          'suelosar-department-labels-zoom-77',
          'suelosar-department-labels-zoom-86',
          'suelosar-department-labels-zoom-94',
          'suelosar-current-location-accuracy',
          'suelosar-current-location-marker',
          'suelosar-personal-marker-circles',
          'suelosar-personal-markers',
        }),
      );
      expect(engine.debugAdministrativeBoundaryLayerIds, hasLength(3));
      final symbolsImmediatelyAfterPdf = await engine
          .debugRenderedReferenceSymbolCount();
      debugPrint(
        'MAPLIBRE_PDF_RESUME_DIAGNOSTIC cycle=${index + 1} '
        'symbols=$symbolsImmediatelyAfterPdf '
        'symbolsBefore=$symbolsBeforePdf '
        'referenceLoaded=${engine.debugReferenceBasemapLoaded} '
        'rendererPaused=${engine.debugRenderingPaused} '
        'styleLoads=${engine.debugStyleLoadCount} '
        'renderResumes=${engine.debugRenderResumeCount} '
        'citySource=${engine.debugCitySourcePresent} '
        'cityLabelVisible=${engine.debugCityLabelLayerVisible} '
        'annotationLayers=${engine.debugNativeAnnotationLayerIds.length} '
        'boundaryLayers=${engine.debugAdministrativeBoundaryLayerIds.length} '
        'labelOpacities=${engine.debugAdministrativeLabelOpacities} '
        'camera=${engine.camera}',
      );
      final renderedSymbols = await _waitForSymbols(
        tester,
        engine,
        minimumCount: symbolsBeforePdf,
      );
      final cameraAfterPdf = engine.camera;
      routeCycles.add({
        'pdf': pdfAssets[index],
        'targetZoom': targetCamera.zoom,
        'targetCenter': [
          targetCamera.center.latitude,
          targetCamera.center.longitude,
        ],
        'symbolsBefore': symbolsBeforePdf,
        'symbolsAfter': renderedSymbols,
        'nativeLayersAfter': engine.debugNativeAnnotationLayerIds.toList(),
        'boundariesAfter': engine.debugAdministrativeBoundaryLayerIds.toList(),
        'zoomPreserved':
            (cameraAfterPdf.zoom - cameraBeforePdf.zoom).abs() < 0.05,
        'centerLatitudePreserved':
            (cameraAfterPdf.center.latitude - cameraBeforePdf.center.latitude)
                .abs() <
            1e-4,
        'centerLongitudePreserved':
            (cameraAfterPdf.center.longitude - cameraBeforePdf.center.longitude)
                .abs() <
            1e-4,
      });
      expect(renderedSymbols, greaterThan(0));
      expect(cameraAfterPdf.zoom, closeTo(cameraBeforePdf.zoom, 0.05));
      expect(
        cameraAfterPdf.center.latitude,
        closeTo(cameraBeforePdf.center.latitude, 1e-4),
      );
      expect(
        cameraAfterPdf.center.longitude,
        closeTo(cameraBeforePdf.center.longitude, 1e-4),
      );
    }

    binding.reportData = {
      'device': 'Android emulator API 37 x86_64 / SwiftShader',
      'buildMode': 'profile',
      'cameraProfiles': {
        'soilPolygonsEnabled': cameraWithSoil,
        'soilPolygonsHidden': cameraWithoutSoil,
      },
      'pdfRouteCycles': routeCycles,
      'finalCamera': {
        'zoom': engine.camera.zoom,
        'latitude': engine.camera.center.latitude,
        'longitude': engine.camera.center.longitude,
      },
    };
    debugPrint('MAPLIBRE_LIFECYCLE_CAMERA_QA ${binding.reportData}');
    expect(tester.takeException(), isNull);
  });
}

Future<Map<String, Object?>> _profileCameraSequence(
  WidgetTester tester,
  MapLibreEngine engine,
  Finder map, {
  required String phase,
}) async {
  final cameraBefore = engine.camera;
  final timings = <FrameTiming>[];
  void collectTimings(List<FrameTiming> batch) => timings.addAll(batch);
  SchedulerBinding.instance.addTimingsCallback(collectTimings);
  for (final delta in const [
    Offset(180, 90),
    Offset(-180, 90),
    Offset(180, -90),
    Offset(-180, -90),
    Offset(120, 150),
    Offset(-120, -150),
  ]) {
    await tester.timedDrag(map, delta, const Duration(milliseconds: 450));
  }
  final anchor = tester.getRect(map).center;
  var minZoomObserved = engine.camera.zoom;
  var maxZoomObserved = engine.camera.zoom;
  for (var cycle = 0; cycle < 4; cycle++) {
    await _pinch(tester, anchor, outward: true);
    minZoomObserved = math.min(minZoomObserved, engine.camera.zoom);
    maxZoomObserved = math.max(maxZoomObserved, engine.camera.zoom);
    await _pinch(tester, anchor, outward: false);
    minZoomObserved = math.min(minZoomObserved, engine.camera.zoom);
    maxZoomObserved = math.max(maxZoomObserved, engine.camera.zoom);
  }
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 400)),
  );
  await tester.pump();
  SchedulerBinding.instance.removeTimingsCallback(collectTimings);

  final cameraAfter = engine.camera;
  expect(
    cameraAfter.center != cameraBefore.center ||
        (cameraAfter.zoom - cameraBefore.zoom).abs() > 0.01,
    isTrue,
    reason: 'The profiling gestures must move or zoom the native map.',
  );
  expect(
    maxZoomObserved - minZoomObserved,
    greaterThan(0.1),
    reason: 'The profiling pinches must change the native zoom.',
  );
  final timing = _summarize(timings);
  debugPrint(
    'MAPLIBRE_CAMERA_PROFILE $phase $timing '
    'cameraMoved=${cameraAfter.center != cameraBefore.center} '
    'zoomRange=${maxZoomObserved - minZoomObserved}',
  );
  return {
    ...timing,
    'cameraMoved': cameraAfter.center != cameraBefore.center,
    'zoomRange': maxZoomObserved - minZoomObserved,
  };
}

Future<void> _pinch(
  WidgetTester tester,
  Offset center, {
  required bool outward,
}) async {
  final left = await tester.startGesture(
    center + const Offset(-60, 0),
    pointer: 21,
  );
  final right = await tester.startGesture(
    center + const Offset(60, 0),
    pointer: 22,
  );
  final direction = outward ? 1.0 : -1.0;
  for (var frame = 0; frame < 24; frame++) {
    await left.moveBy(Offset(-2.5 * direction, 0));
    await right.moveBy(Offset(2.5 * direction, 0));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await left.up();
  await right.up();
  await tester.pump(const Duration(milliseconds: 180));
}

Future<int> _waitForSymbols(
  WidgetTester tester,
  MapLibreEngine engine, {
  int minimumCount = 1,
}) async {
  for (var attempt = 0; attempt < 80; attempt++) {
    final count = await tester.runAsync(
      engine.debugRenderedReferenceSymbolCount,
    );
    if (count != null && count >= minimumCount) return count;
    await tester.pump(const Duration(milliseconds: 100));
  }
  fail(
    'MapLibre rendered fewer than $minimumCount locality or administrative symbols after resume.',
  );
}

Future<void> _moveToAndWaitForIdle(
  WidgetTester tester,
  MapLibreEngine engine,
  LatLng center,
  double zoom,
) async {
  final previousIdleCount = engine.debugCameraIdleCount;
  engine.move(center, zoom);
  await _waitUntil(
    tester,
    () =>
        engine.debugCameraIdleCount > previousIdleCount &&
        (engine.camera.zoom - zoom).abs() < 0.05 &&
        (engine.camera.center.latitude - center.latitude).abs() < 1e-4 &&
        (engine.camera.center.longitude - center.longitude).abs() < 1e-4,
  );
}

Future<void> _waitUntil(
  WidgetTester tester,
  bool Function() condition, {
  int attempts = 200,
}) async {
  for (var attempt = 0; attempt < attempts; attempt++) {
    if (condition()) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
  fail('Timed out waiting for MapLibre lifecycle state.');
}

Map<String, Object?> _summarize(List<FrameTiming> frames) {
  final total = frames.map((frame) => frame.totalSpan.inMicroseconds).toList()
    ..sort();
  final ui = frames.map((frame) => frame.buildDuration.inMicroseconds).toList()
    ..sort();
  final raster =
      frames.map((frame) => frame.rasterDuration.inMicroseconds).toList()
        ..sort();
  int percentile(List<int> values, double fraction) =>
      values.isEmpty ? 0 : values[((values.length - 1) * fraction).round()];
  return {
    'frames': frames.length,
    'totalMedianUs': percentile(total, 0.5),
    'totalP95Us': percentile(total, 0.95),
    'totalMaxUs': total.isEmpty ? 0 : total.last,
    'over16_67ms': total.where((value) => value > 16667).length,
    'over33_33ms': total.where((value) => value > 33333).length,
    'uiP95Us': percentile(ui, 0.95),
    'rasterP95Us': percentile(raster, 0.95),
  };
}
