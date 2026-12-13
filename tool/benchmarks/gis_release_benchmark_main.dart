import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:suelosar/constants/asset_paths.dart';
import 'package:suelosar/gis/gis_map_screen.dart';
import 'package:suelosar/gis/gis_render_metrics.dart';
import 'package:suelosar/gis/gis_repository.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _ReleaseBenchmarkApp());
}

class _ReleaseBenchmarkApp extends StatefulWidget {
  const _ReleaseBenchmarkApp();

  @override
  State<_ReleaseBenchmarkApp> createState() => _ReleaseBenchmarkAppState();
}

class _ReleaseBenchmarkAppState extends State<_ReleaseBenchmarkApp> {
  late final Stopwatch _elapsed;
  late final GisRenderMetrics _renderMetrics;
  late final PmTilesGisRepository _repository;
  final List<FrameTiming> _frameBatch = <FrameTiming>[];
  Timer? _sampleTimer;

  @override
  void initState() {
    super.initState();
    _elapsed = Stopwatch()..start();
    _renderMetrics = GisRenderMetrics();
    _repository = PmTilesGisRepository.fromAsset(
      assetPath: AssetPaths.gisPmTiles,
      versionAssetPath: AssetPaths.gisPmTilesVersion,
      layerName: AssetPaths.gisLayerName,
    );
    SchedulerBinding.instance.addTimingsCallback(_onFrameTimings);
    _sampleTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final snapshot = _renderMetrics.snapshot();
      final cache = _repository.cacheMetrics;
      debugPrint(
        'GIS_RELEASE_SAMPLE ${jsonEncode(<String, Object?>{'elapsed_ms': _elapsed.elapsedMilliseconds, 'visible_tiles': snapshot.visibleTileCount, 'prefetched_tiles': snapshot.prefetchedTileCount, 'rendered_tile_entries': snapshot.renderedTileCacheSize, 'decoded_tiles': cache.decodedTileCount, 'decode_us': cache.totalDecodeDuration.inMicroseconds, 'cache_hits': cache.cacheHitCount, 'coalesced': cache.coalescedRequestCount, 'polygons': snapshot.submittedPolygonCount, 'vertices': snapshot.submittedVertexCount, 'paint_count': snapshot.paintCount, 'paint_us': snapshot.totalPaintDuration.inMicroseconds, 'generation_count': snapshot.polygonGenerationCount, 'generation_us': snapshot.totalPolygonGenerationDuration.inMicroseconds})}',
      );
    });
  }

  void _onFrameTimings(List<FrameTiming> timings) {
    _frameBatch.addAll(timings);
    if (_frameBatch.length < 20) return;
    final durations =
        _frameBatch
            .map((timing) => timing.totalSpan.inMicroseconds / 1000)
            .toList()
          ..sort();
    final ui = _frameBatch
        .map((timing) => timing.buildDuration.inMicroseconds / 1000)
        .toList();
    final raster = _frameBatch
        .map((timing) => timing.rasterDuration.inMicroseconds / 1000)
        .toList();
    debugPrint(
      'GIS_RELEASE_FRAMES ${jsonEncode(<String, Object?>{'elapsed_ms': _elapsed.elapsedMilliseconds, 'count': durations.length, 'mean_ms': durations.reduce((a, b) => a + b) / durations.length, 'p95_ms': durations[((durations.length - 1) * .95).round()], 'ui_mean_ms': ui.reduce((a, b) => a + b) / ui.length, 'raster_mean_ms': raster.reduce((a, b) => a + b) / raster.length, 'over_16_7ms': durations.where((value) => value > 16.7).length})}',
    );
    _frameBatch.clear();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: GisMapScreen(repository: _repository, renderMetrics: _renderMetrics),
  );

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onFrameTimings);
    _sampleTimer?.cancel();
    _renderMetrics.dispose();
    unawaited(_repository.close());
    super.dispose();
  }
}
