import 'dart:math' as math;

/// Segunda validación geométrica en Dart para los resultados de selección del
/// motor nativo.
///
/// Motivo: en San Luis, `featuresAtPoint` de MapLibre nativo devolvió una
/// unidad cuyo agujero contenía el punto tocado (Buena Esperanza|182 para un
/// punto dentro de Buena Esperanza|1). La causa interna no está demostrada: el
/// motor es precompilado. Por eso el resultado nativo se acepta solo si el
/// punto tocado pertenece realmente al polígono.
///
/// Convenciones:
/// - Geometrías soportadas: `Polygon` y `MultiPolygon` (GeoJSON, RFC 7946).
/// - Posiciones `[longitud, latitud]` en grados. El orden es longitud primero.
/// - En cada polígono, el primer anillo es el exterior y los siguientes son
///   agujeros. No se depende de la orientación de los anillos: la pertenencia
///   se resuelve por paridad (even-odd), que es independiente del sentido.
/// - Un anillo necesita al menos tres posiciones distintas. Si no está cerrado
///   explícitamente, se cierra de forma implícita.
/// - Límites: un punto sobre el borde del exterior **pertenece** al polígono.
///   Un punto sobre el borde de un agujero **también pertenece** al polígono
///   (el agujero se trata como abierto). Un punto estrictamente dentro de un
///   agujero **no** pertenece. La tolerancia de borde es [boundaryToleranceDeg].
/// - Geometrías inválidas o no soportadas devuelven `false`: no se aceptan
///   como coincidencia.
/// - Esta validación usa solo la geometría. No usa `OBJECTID` ni
///   `unitIdentityKey`: la identidad de unidad se resuelve aguas arriba.
const double boundaryToleranceDeg = 1e-9;

/// Indica si [longitude], [latitude] pertenece a la geometría GeoJSON descrita
/// por [type] y [coordinates].
bool geoJsonGeometryContainsPoint({
  required String type,
  required Object? coordinates,
  required double longitude,
  required double latitude,
}) {
  if (!longitude.isFinite || !latitude.isFinite) return false;
  final List<Object?>? polygons = switch (type) {
    'Polygon' => <Object?>[coordinates],
    'MultiPolygon' => coordinates is List<Object?> ? coordinates : null,
    _ => null,
  };
  if (polygons == null || polygons.isEmpty) return false;
  for (final polygon in polygons) {
    if (_polygonContains(polygon, longitude, latitude)) return true;
  }
  return false;
}

/// Devuelve true si el polígono (lista de anillos) contiene el punto.
bool _polygonContains(Object? polygon, double x, double y) {
  if (polygon is! List<Object?> || polygon.isEmpty) return false;
  final outer = _parseRing(polygon.first);
  if (outer == null) return false;
  if (_locateInRing(outer, x, y) == _RingLocation.outside) return false;
  for (var index = 1; index < polygon.length; index++) {
    final hole = _parseRing(polygon[index]);
    // Un agujero inválido invalida el polígono: no hay forma segura de decidir.
    if (hole == null) return false;
    if (_locateInRing(hole, x, y) == _RingLocation.inside) return false;
  }
  return true;
}

enum _RingLocation { outside, boundary, inside }

/// Convierte un anillo GeoJSON en una lista de posiciones `(x, y)`.
/// Devuelve null si el anillo es inválido o tiene menos de tres posiciones
/// distintas.
List<(double, double)>? _parseRing(Object? raw) {
  if (raw is! List<Object?>) return null;
  final points = <(double, double)>[];
  for (final position in raw) {
    if (position is! List<Object?> || position.length < 2) return null;
    final x = position[0];
    final y = position[1];
    if (x is! num || y is! num) return null;
    final dx = x.toDouble();
    final dy = y.toDouble();
    if (!dx.isFinite || !dy.isFinite) return null;
    points.add((dx, dy));
  }
  // Quita el cierre explícito (primera == última) para contar las distintas.
  if (points.length > 1 && points.first == points.last) {
    points.removeLast();
  }
  final distinct = points.toSet();
  if (distinct.length < 3) return null;
  return points;
}

_RingLocation _locateInRing(List<(double, double)> ring, double x, double y) {
  final count = ring.length;
  var inside = false;
  for (var i = 0, j = count - 1; i < count; j = i++) {
    final (xi, yi) = ring[i];
    final (xj, yj) = ring[j];
    if (_distanceToSegment(x, y, xj, yj, xi, yi) <= boundaryToleranceDeg) {
      return _RingLocation.boundary;
    }
    final crosses = (yi > y) != (yj > y);
    if (crosses && x < (xj - xi) * (y - yi) / (yj - yi) + xi) {
      inside = !inside;
    }
  }
  return inside ? _RingLocation.inside : _RingLocation.outside;
}

/// Distancia mínima de (px, py) al segmento (ax, ay)–(bx, by).
double _distanceToSegment(
  double px,
  double py,
  double ax,
  double ay,
  double bx,
  double by,
) {
  final dx = bx - ax;
  final dy = by - ay;
  final lengthSquared = dx * dx + dy * dy;
  final t = lengthSquared == 0
      ? 0.0
      : (((px - ax) * dx + (py - ay) * dy) / lengthSquared).clamp(0.0, 1.0);
  final cx = ax + dx * t - px;
  final cy = ay + dy * t - py;
  return math.sqrt(cx * cx + cy * cy);
}

/// Candidato nativo ya resuelto a datos planos, para decidir sin el motor.
class SoilHitCandidate {
  const SoilHitCandidate({
    required this.sourceKnown,
    required this.validatesHitGeometry,
    required this.hasGeometry,
    this.type = '',
    this.coordinates,
  });

  /// La fuente del feature está registrada en el motor.
  final bool sourceKnown;

  /// La fuente pide validación geométrica (`validatesHitGeometry`).
  final bool validatesHitGeometry;

  /// El feature trae geometría.
  final bool hasGeometry;

  final String type;
  final Object? coordinates;
}

/// Elige el índice del candidato nativo que corresponde al toque
/// ([longitude], [latitude]).
///
/// - Si ninguna fuente pide validación, conserva el comportamiento histórico:
///   devuelve el primer candidato (índice 0), o null si la lista está vacía.
/// - Si alguna la pide, recorre los candidatos en orden:
///   - Un candidato de fuente desconocida o sin geometría detiene la búsqueda
///     con null (mismo criterio que antes).
///   - Un candidato de fuente sin validación se acepta tal cual.
///   - Un candidato validado se acepta solo si la geometría contiene el punto.
/// - Si ninguno cumple, devuelve null: la capa de selección cae en la
///   decodificación Dart existente.
int? selectSoilHitIndex(
  List<SoilHitCandidate> candidates, {
  required bool anySourceValidates,
  required double longitude,
  required double latitude,
}) {
  if (candidates.isEmpty) return null;
  if (!anySourceValidates) return 0;
  for (var index = 0; index < candidates.length; index++) {
    final candidate = candidates[index];
    if (!candidate.sourceKnown || !candidate.hasGeometry) return null;
    if (!candidate.validatesHitGeometry) return index;
    if (geoJsonGeometryContainsPoint(
      type: candidate.type,
      coordinates: candidate.coordinates,
      longitude: longitude,
      latitude: latitude,
    )) {
      return index;
    }
  }
  return null;
}
