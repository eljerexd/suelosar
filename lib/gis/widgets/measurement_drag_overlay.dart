import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../engine/soil_map_engine.dart';
import '../measurement_render_style.dart';

/// Measurement being dragged (lines, fill and vertex circles), painted by
/// Flutter in the same frame as the pointer. Engines that draw measurements
/// natively apply each new geometry asynchronously, so they would trail it.
class MeasurementDragOverlay extends CustomPainter {
  const MeasurementDragOverlay({
    required this.points,
    required this.isArea,
    required this.color,
    required this.markers,
    required this.project,
  });

  final List<LatLng> points;
  final bool isArea;
  final Color color;

  /// Geometry is clipped around them. Labeled vertices that are not Flutter
  /// widgets are painted here; the rest are already drawn underneath.
  final List<SoilMapMeasurementMarker> markers;
  final Offset? Function(LatLng point) project;

  @override
  void paint(Canvas canvas, Size size) {
    final offsets = [for (final point in points) ?project(point)];
    if (offsets.length < 2 || offsets.length != points.length) return;

    var holes = Path();
    for (final marker in markers) {
      final center = project(marker.point);
      if (center == null) continue;
      final hole = Path();
      if (marker.label.isEmpty) {
        hole.addRect(
          Rect.fromCenter(
            center: center,
            width: marker.size.width,
            height: marker.size.height,
          ),
        );
      } else {
        hole.addOval(Rect.fromCircle(center: center, radius: marker.radius));
      }
      holes = Path.combine(PathOperation.union, holes, hole);
    }
    canvas.save();
    canvas.clipPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Offset.zero & size),
        holes,
      ),
    );

    final closed = isArea && offsets.length >= 3;
    final path = Path()..addPolygon(offsets, closed);
    if (closed) {
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(
            alpha: MeasurementRenderStyles.activeAreaFillOpacity,
          ),
      );
    }
    final stroke = isArea
        ? MeasurementRenderStyles.activeAreaOutline
        : MeasurementRenderStyles.activeDistance;
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = color
        ..strokeWidth = stroke.width
        ..strokeCap = stroke.cap
        ..strokeJoin = stroke.join,
    );
    canvas.restore();

    for (final marker in markers) {
      if (marker.useFlutterOverlay || marker.label.isEmpty) continue;
      final center = project(marker.point);
      if (center != null) _paintVertex(canvas, center, marker);
    }
  }

  /// Same look as the native vertex: stroke outside the radius, bold number.
  void _paintVertex(
    Canvas canvas,
    Offset center,
    SoilMapMeasurementMarker marker,
  ) {
    canvas.drawCircle(center, marker.radius, Paint()..color = marker.fillColor);
    canvas.drawCircle(
      center,
      marker.radius + marker.strokeWidth / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = marker.strokeWidth
        ..color = marker.strokeColor,
    );
    final number = TextPainter(
      text: TextSpan(
        text: marker.label,
        style: TextStyle(
          color: marker.textColor,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    number.paint(canvas, center - number.size.center(Offset.zero));
    number.dispose();
  }

  // The point lists are mutated in place while dragging.
  @override
  bool shouldRepaint(MeasurementDragOverlay oldDelegate) => true;
}
