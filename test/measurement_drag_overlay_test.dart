import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:suelosar/gis/engine/maplibre_measurement_data.dart';
import 'package:suelosar/gis/widgets/measurement_drag_overlay.dart';

void main() {
  testWidgets('dibuja el área que se está arrastrando', (tester) async {
    await tester.pumpWidget(
      Center(
        child: CustomPaint(
          size: const Size(200, 200),
          painter: MeasurementDragOverlay(
            points: const [LatLng(10, 10), LatLng(10, 90), LatLng(90, 90)],
            isArea: true,
            color: Colors.blue,
            markers: const [],
            project: (p) => Offset(p.longitude, p.latitude),
          ),
        ),
      ),
    );

    expect(
      find.byType(CustomPaint),
      paints
        ..path()
        ..path(),
    );
  });

  test('mover la medición activa no cambia el envío de las guardadas', () {
    String savedAt(int version) => MapLibreMeasurementData.build(
      distancePoints: [const LatLng(-34, -58), LatLng(-35, -58.0 - version)],
      areaPoints: const [],
      activeColor: Colors.blue,
      savedMeasurements: const [],
      activeMarkers: const [],
      snapshotVersion: version,
    ).saved;

    expect(savedAt(1), savedAt(2));
    expect(jsonDecode(savedAt(1))['type'], 'FeatureCollection');
  });
}
