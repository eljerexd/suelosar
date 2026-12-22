// Genera assets/maps/agronomic_reference_map_san_luis.json con el mismo esquema
// que los mapas de referencia de Córdoba y Santa Fe.
//
// Fuentes (consultadas en el momento de generar; el JSON guarda la fecha):
//  * IGN WFS (wms.ign.gob.ar/geoserver/ign/wfs): provincia, departamento,
//    vial_nacional, vial_provincial y lineas_de_aguas_continentales_perenne.
//  * GeoRef Argentina API v2.0 /localidades?provincia=74: localidades oficiales.
//
// Uso (desde la raíz del repositorio):
//   dart run tool/build_san_luis_reference_map.dart
//
// No requiere paquetes externos. No modifica ningún otro asset.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

const _outputPath = 'assets/maps/agronomic_reference_map_san_luis.json';
const _userAgent = 'SuelosAR-reference-builder';
const _provinceCode = '74';
const _capitalLocalityId = '74056150';
// Caja que contiene San Luis; el recorte fino se hace contra el polígono.
const _bboxCql = "BBOX(geom,-67.7,-36.2,-64.7,-31.7,'EPSG:4326')";
const _provinceCql = "nam ILIKE '%San Luis%'";

typedef Lonlat = List<double>;
typedef Ring = List<Lonlat>;

Future<void> main() async {
  stdout.writeln('Descargando capas IGN…');
  final province = await _wfs('provincia', _provinceCql);
  final departments = await _wfs('departamento', _bboxCql);
  final nationalRoads = await _wfs('vial_nacional', _bboxCql);
  final provincialRoads = await _wfs('vial_provincial', _bboxCql);
  final rivers = await _wfs('lineas_de_aguas_continentales_perenne', _bboxCql);

  stdout.writeln('Descargando localidades GeoRef…');
  final localities = await _georefLocalities();

  final provinceFeatures = _features(province);
  if (provinceFeatures.length != 1) {
    throw StateError(
      'Se esperaba 1 polígono de San Luis y llegaron '
      '${provinceFeatures.length}.',
    );
  }
  final provinceGeometry = provinceFeatures.single['geometry'] as Map;
  final provincePolygons = _polygons(provinceGeometry);
  final provinceRings = [for (final polygon in provincePolygons) ...polygon];
  final bbox = _bounds(provinceRings);

  final layers = <String, Object>{
    'provincialBoundaries': [
      for (final ring in provinceRings) _rounded(ring),
    ],
    'departmentBoundaries': <Object>[],
    'departmentLabels': <Object>[],
    'majorRivers': [
      for (final line in _clipAll(_lines(rivers), provinceRings)) _rounded(line),
    ],
    'nationalRoads': [
      for (final line in _clipAll(_lines(nationalRoads), provinceRings))
        _rounded(line),
    ],
    'provincialRoads': [
      for (final line in _clipAll(_lines(provincialRoads), provinceRings))
        _rounded(line),
    ],
    'majorCities': [
      for (final locality in localities) _city(locality),
    ],
  };

  final departmentBoundaries = <Object>[];
  final departmentLabels = <Object>[];
  for (final feature in _features(departments)) {
    final properties = feature['properties'] as Map;
    final code = properties['in1']?.toString() ?? '';
    if (!code.startsWith(_provinceCode)) continue;
    final rings = [
      for (final polygon in _polygons(feature['geometry'] as Map))
        ...polygon,
    ];
    // Anillos completos y cerrados, como en las demás provincias: recortarlos
    // contra el borde provincial los parte en tramos sueltos.
    departmentBoundaries.addAll([
      for (final ring in rings) _rounded(_closedAsLine(ring)),
    ]);
    final label = _centroid(rings.first);
    departmentLabels.add({
      'name': properties['nam'].toString(),
      'lat': _round5(label[1]),
      'lon': _round5(label[0]),
    });
  }
  layers['departmentBoundaries'] = departmentBoundaries;
  layers['departmentLabels'] = departmentLabels;

  final document = <String, Object>{
    'schema': 1,
    'name': 'SuelosAR agronomic reference basemap — San Luis',
    'crs': 'EPSG:4326',
    'projection':
        'WGS84 lon/lat rendered by flutter_map with the same Web Mercator camera as soil PMTiles',
    'source':
        'Instituto Geografico Nacional de la Republica Argentina WFS '
        '(wms.ign.gob.ar/geoserver/ign/wfs), clipped to the real San Luis '
        'province polygon (layer ign:provincia). Departments: ign:departamento '
        'filtered by in1 starting with 74. Roads: ign:vial_nacional and '
        'ign:vial_provincial. Rivers: ign:lineas_de_aguas_continentales_perenne.',
    'localitySource':
        'GeoRef Argentina API v2.0 /localidades?provincia=74; official '
        'locality IDs, categories, centroids and department IDs. Importance '
        'is assigned by rule: capital primary; "Localidad simple" and '
        '"Componente de localidad compuesta" tertiary (minZoom 9.5, fadeInEndZoom 10.3); '
        '"Entidad" quaternary (minZoom 11.5, fadeInEndZoom 12.3). No curated '
        'secondary localities exist for San Luis.',
    'localitySourceDate': DateTime.now().toUtc().toIso8601String().substring(0, 10),
    'bbox': [
      _round5(bbox[0]),
      _round5(bbox[1]),
      _round5(bbox[2]),
      _round5(bbox[3]),
    ],
    'layers': layers,
  };

  final file = File(_outputPath);
  await file.writeAsString(jsonEncode(document));
  stdout.writeln(
    'OK $_outputPath: ${departmentLabels.length} departamentos, '
    '${(layers['majorCities'] as List).length} localidades, '
    '${(layers['majorRivers'] as List).length} tramos de ríos, '
    '${(layers['nationalRoads'] as List).length} tramos nacionales, '
    '${(layers['provincialRoads'] as List).length} tramos provinciales.',
  );
}

// ---------------------------------------------------------------- descarga

Future<Map<String, dynamic>> _wfs(String layer, String cql) async {
  final uri = Uri.https('wms.ign.gob.ar', '/geoserver/ign/wfs', {
    'service': 'WFS',
    'version': '2.0.0',
    'request': 'GetFeature',
    'typeNames': 'ign:$layer',
    'outputFormat': 'application/json',
    'CQL_FILTER': cql,
  });
  return _getJson(uri);
}

Future<List<Map<String, dynamic>>> _georefLocalities() async {
  final uri = Uri.https('apis.datos.gob.ar', '/georef/api/localidades', {
    'provincia': _provinceCode,
    'max': '5000',
    'campos': 'id,nombre,categoria,centroide,departamento,provincia',
  });
  final json = await _getJson(uri);
  return [
    for (final item in (json['localidades'] as List))
      item as Map<String, dynamic>,
  ];
}

Future<Map<String, dynamic>> _getJson(Uri uri) async {
  const attempts = 4;
  for (var attempt = 1; attempt <= attempts; attempt++) {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 60);
    try {
      final request = await client
          .getUrl(uri)
          .timeout(const Duration(seconds: 200));
      request.headers.set(HttpHeaders.userAgentHeader, _userAgent);
      final response = await request.close().timeout(
        const Duration(seconds: 200),
      );
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode == 200) {
        return jsonDecode(body) as Map<String, dynamic>;
      }
      stderr.writeln('HTTP ${response.statusCode} (intento $attempt)');
    } catch (error) {
      stderr.writeln('Error de red (intento $attempt): $error');
    } finally {
      client.close(force: true);
    }
    if (attempt < attempts) {
      await Future<void>.delayed(const Duration(seconds: 15));
    }
  }
  throw StateError('No se pudo obtener $uri tras $attempts intentos.');
}

// ---------------------------------------------------------------- geometría

List<Map<String, dynamic>> _features(Map<String, dynamic> collection) => [
  for (final f in (collection['features'] as List))
    f as Map<String, dynamic>,
];

/// Devuelve cada polígono como lista de anillos (exterior primero).
List<List<Ring>> _polygons(Map geometry) {
  final type = geometry['type'];
  final coordinates = geometry['coordinates'] as List;
  List<Ring> rings(List polygon) => [
    for (final ring in polygon) _ring(ring as List),
  ];
  if (type == 'Polygon') return [rings(coordinates)];
  if (type == 'MultiPolygon') {
    return [for (final polygon in coordinates) rings(polygon as List)];
  }
  throw StateError('Geometría no soportada: $type');
}

Ring _ring(List points) => [
  for (final p in points)
    [(p[0] as num).toDouble(), (p[1] as num).toDouble()],
];

List<List<Lonlat>> _lines(Map<String, dynamic> collection) {
  final lines = <List<Lonlat>>[];
  for (final feature in _features(collection)) {
    final geometry = feature['geometry'] as Map;
    final type = geometry['type'];
    final coordinates = geometry['coordinates'] as List;
    if (type == 'LineString') {
      lines.add(_ring(coordinates));
    } else if (type == 'MultiLineString') {
      for (final line in coordinates) {
        lines.add(_ring(line as List));
      }
    }
  }
  return lines;
}

List<Lonlat> _closedAsLine(Ring ring) => [...ring, ring.first];

List<double> _bounds(List<Ring> rings) {
  var minLon = double.infinity;
  var minLat = double.infinity;
  var maxLon = -double.infinity;
  var maxLat = -double.infinity;
  for (final ring in rings) {
    for (final p in ring) {
      minLon = math.min(minLon, p[0]);
      minLat = math.min(minLat, p[1]);
      maxLon = math.max(maxLon, p[0]);
      maxLat = math.max(maxLat, p[1]);
    }
  }
  return [minLon, minLat, maxLon, maxLat];
}

List<double> _centroid(Ring ring) {
  var area = 0.0;
  var cx = 0.0;
  var cy = 0.0;
  for (var i = 0; i < ring.length - 1; i++) {
    final a = ring[i];
    final b = ring[i + 1];
    final cross = a[0] * b[1] - b[0] * a[1];
    area += cross;
    cx += (a[0] + b[0]) * cross;
    cy += (a[1] + b[1]) * cross;
  }
  if (area.abs() < 1e-12) {
    var sx = 0.0;
    var sy = 0.0;
    for (final p in ring) {
      sx += p[0];
      sy += p[1];
    }
    return [sx / ring.length, sy / ring.length];
  }
  return [cx / (3 * area), cy / (3 * area)];
}

// ---------------------------------------------------------------- recorte

List<List<Lonlat>> _clipAll(
  List<List<Lonlat>> lines,
  List<Ring> rings,
) => [for (final line in lines) ..._clipLine(line, rings)];

/// Recorta una polilínea al interior de los anillos (regla par-impar).
List<List<Lonlat>> _clipLine(List<Lonlat> line, List<Ring> rings) {
  final edges = <List<Lonlat>>[];
  for (final ring in rings) {
    for (var i = 0; i < ring.length - 1; i++) {
      edges.add([ring[i], ring[i + 1]]);
    }
  }
  final pieces = <List<Lonlat>>[];
  for (var i = 0; i < line.length - 1; i++) {
    final a = line[i];
    final b = line[i + 1];
    final ts = <double>[0, 1];
    for (final edge in edges) {
      final t = _intersectionParam(a, b, edge[0], edge[1]);
      if (t != null && t > 0 && t < 1) ts.add(t);
    }
    ts.sort();
    for (var k = 0; k < ts.length - 1; k++) {
      final t0 = ts[k];
      final t1 = ts[k + 1];
      if (t1 - t0 < 1e-12) continue;
      final mid = (t0 + t1) / 2;
      final midPoint = [
        a[0] + (b[0] - a[0]) * mid,
        a[1] + (b[1] - a[1]) * mid,
      ];
      if (!_insideRings(midPoint, edges)) continue;
      final p0 = [a[0] + (b[0] - a[0]) * t0, a[1] + (b[1] - a[1]) * t0];
      final p1 = [a[0] + (b[0] - a[0]) * t1, a[1] + (b[1] - a[1]) * t1];
      pieces.add([p0, p1]);
    }
  }
  return _joinPieces(pieces);
}



/// Parámetro t del punto de intersección del segmento a→b con c→d, o null.
double? _intersectionParam(Lonlat a, Lonlat b, Lonlat c, Lonlat d) {
  final rx = b[0] - a[0];
  final ry = b[1] - a[1];
  final sx = d[0] - c[0];
  final sy = d[1] - c[1];
  final denom = rx * sy - ry * sx;
  if (denom.abs() < 1e-15) return null;
  final qx = c[0] - a[0];
  final qy = c[1] - a[1];
  final t = (qx * sy - qy * sx) / denom;
  final u = (qx * ry - qy * rx) / denom;
  if (u < 0 || u > 1) return null;
  return t;
}

bool _insideRings(Lonlat p, List<List<Lonlat>> edges) {
  var inside = false;
  for (final edge in edges) {
    final a = edge[0];
    final b = edge[1];
    if ((a[1] > p[1]) != (b[1] > p[1])) {
      final x = a[0] + (p[1] - a[1]) * (b[0] - a[0]) / (b[1] - a[1]);
      if (p[0] < x) inside = !inside;
    }
  }
  return inside;
}

List<List<Lonlat>> _joinPieces(List<List<Lonlat>> pieces) {
  final lines = <List<Lonlat>>[];
  List<Lonlat>? current;
  for (final piece in pieces) {
    final start = piece[0];
    final end = piece[1];
    if (current != null && _same(current.last, start)) {
      current.add(end);
    } else {
      if (current != null && current.length > 1) lines.add(current);
      current = [start, end];
    }
  }
  if (current != null && current.length > 1) lines.add(current);
  return lines;
}

bool _same(Lonlat a, Lonlat b) =>
    (a[0] - b[0]).abs() < 1e-9 && (a[1] - b[1]).abs() < 1e-9;

// ---------------------------------------------------------------- salida

List<Object> _rounded(List<Lonlat> line) => [
  for (final p in line) [_round5(p[0]), _round5(p[1])],
];

double _round5(double value) => double.parse(value.toStringAsFixed(5));

/// Misma regla de visibilidad que Buenos Aires y Córdoba:
///  * capital: primaria, siempre visible (sin zoom mínimo);
///  * localidad simple o compuesta: terciaria, z9.5 → z10.3;
///  * entidad: cuaternaria, z11.5 → z12.3.
/// San Luis no tiene lista curada de secundarias, así que no asigna ninguna.
Map<String, Object?> _city(Map<String, dynamic> locality) {
  final id = locality['id'].toString();
  final category = locality['categoria'].toString();
  final centroid = locality['centroide'] as Map;
  final department = locality['departamento'] as Map;
  final isCapital = id == _capitalLocalityId;
  final isEntity = category == 'Entidad';
  final importance = isCapital
      ? 'primary'
      : (isEntity ? 'quaternary' : 'tertiary');
  return {
    'name': locality['nombre'].toString(),
    'lat': _round5((centroid['lat'] as num).toDouble()),
    'lon': _round5((centroid['lon'] as num).toDouble()),
    'importance': importance,
    'sourceId': id,
    'sourceCategory': category,
    'departmentId': department['id'].toString(),
    'departmentName': department['nombre'].toString(),
    'provinceCode': _provinceCode,
    if (!isCapital) ...{
      'minZoom': isEntity ? 11.5 : 9.5,
      'fadeInEndZoom': isEntity ? 12.3 : 10.3,
      'markerRadius': 2.3,
      'officialSupplement': true,
    },
  };
}
