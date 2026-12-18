import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/gis/engine/soil_hit_geometry.dart';

bool _polygon(Object? coordinates, double lon, double lat) =>
    geoJsonGeometryContainsPoint(
      type: 'Polygon',
      coordinates: coordinates,
      longitude: lon,
      latitude: lat,
    );

// Cuadrado 0..10 con agujero 3..7 (anillo exterior antihorario, agujero
// horario: la prueba no depende de la orientación).
final _squareWithHole = <Object?>[
  [
    [0, 0],
    [0, 10],
    [10, 10],
    [10, 0],
    [0, 0],
  ],
  [
    [3, 3],
    [7, 3],
    [7, 7],
    [3, 7],
    [3, 3],
  ],
];

// Cuadrado 0..10 con dos agujeros (1..3 y 6..8 en lon, 4..6 en lat).
final _squareWithTwoHoles = <Object?>[
  [
    [0, 0],
    [10, 0],
    [10, 10],
    [0, 10],
    [0, 0],
  ],
  [
    [1, 4],
    [3, 4],
    [3, 6],
    [1, 6],
    [1, 4],
  ],
  [
    [6, 4],
    [8, 4],
    [8, 6],
    [6, 6],
    [6, 4],
  ],
];

void main() {
  _selectionGroup();
  group('Polygon sintético con agujero', () {
    test('punto dentro del exterior y fuera del agujero es válido', () {
      expect(_polygon(_squareWithHole, 1, 1), isTrue);
    });

    test('punto dentro del agujero no pertenece al polígono', () {
      expect(_polygon(_squareWithHole, 5, 5), isFalse);
    });

    test('punto fuera del polígono no pertenece', () {
      expect(_polygon(_squareWithHole, 11, 5), isFalse);
      expect(_polygon(_squareWithHole, -1, -1), isFalse);
    });

    test('punto sobre el límite exterior pertenece (esquina y lado)', () {
      expect(_polygon(_squareWithHole, 0, 0), isTrue);
      expect(_polygon(_squareWithHole, 0, 5), isTrue);
      expect(_polygon(_squareWithHole, 10, 5), isTrue);
    });

    test('punto sobre el límite de un agujero pertenece al polígono', () {
      expect(_polygon(_squareWithHole, 3, 5), isTrue);
      expect(_polygon(_squareWithHole, 5, 7), isTrue);
      expect(_polygon(_squareWithHole, 3, 3), isTrue);
    });

    test('coordenadas cercanas al límite se deciden por tolerancia', () {
      // 1e-10 fuera del lado exterior: dentro de la tolerancia de borde.
      expect(_polygon(_squareWithHole, -1e-10, 5), isTrue);
      // 1e-3 fuera del lado exterior: claramente fuera.
      expect(_polygon(_squareWithHole, -1e-3, 5), isFalse);
      // 1e-3 fuera del agujero (lado izquierdo): sigue perteneciendo.
      expect(_polygon(_squareWithHole, 2.999, 5), isTrue);
      // 1e-3 dentro del agujero (desde su borde): no pertenece.
      expect(_polygon(_squareWithHole, 3.001, 5), isFalse);
      expect(_polygon(_squareWithHole, 3.999, 5), isFalse);
    });
  });

  group('Polygon con varios agujeros', () {
    test('dentro de cada agujero no pertenece', () {
      expect(_polygon(_squareWithTwoHoles, 2, 5), isFalse);
      expect(_polygon(_squareWithTwoHoles, 7, 5), isFalse);
    });

    test('entre agujeros y dentro del exterior pertenece', () {
      expect(_polygon(_squareWithTwoHoles, 5, 5), isTrue);
      expect(_polygon(_squareWithTwoHoles, 0.5, 0.5), isTrue);
      expect(_polygon(_squareWithTwoHoles, 9, 9), isTrue);
    });

    test('bordes de ambos agujeros pertenecen', () {
      expect(_polygon(_squareWithTwoHoles, 1, 5), isTrue);
      expect(_polygon(_squareWithTwoHoles, 6, 4), isTrue);
    });
  });

  group('MultiPolygon', () {
    final multi = <Object?>[
      _squareWithHole,
      [
        [
          [20, 0],
          [30, 0],
          [30, 10],
          [20, 10],
          [20, 0],
        ],
      ],
    ];

    test('punto dentro de la segunda parte pertenece', () {
      expect(
        geoJsonGeometryContainsPoint(
          type: 'MultiPolygon',
          coordinates: multi,
          longitude: 25,
          latitude: 5,
        ),
        isTrue,
      );
    });

    test('punto dentro del agujero de la primera parte no pertenece', () {
      expect(
        geoJsonGeometryContainsPoint(
          type: 'MultiPolygon',
          coordinates: multi,
          longitude: 5,
          latitude: 5,
        ),
        isFalse,
      );
    });

    test('punto fuera de todas las partes no pertenece', () {
      expect(
        geoJsonGeometryContainsPoint(
          type: 'MultiPolygon',
          coordinates: multi,
          longitude: 15,
          latitude: 5,
        ),
        isFalse,
      );
    });
  });

  group('Orden longitud/latitud y orientación', () {
    final rectangle = <Object?>[
      [
        [10, 0],
        [20, 0],
        [20, 5],
        [10, 5],
        [10, 0],
      ],
    ];

    test('la longitud va primero: lon 15, lat 2 pertenece', () {
      expect(_polygon(rectangle, 15, 2), isTrue);
    });

    test('intercambiar lon y lat no pertenece', () {
      expect(_polygon(rectangle, 2, 15), isFalse);
    });

    test('la orientación del anillo no altera el resultado', () {
      final reversed = <Object?>[
        (rectangle.first as List<Object?>).reversed.toList(),
      ];
      expect(_polygon(reversed, 15, 2), isTrue);
      expect(_polygon(reversed, 25, 2), isFalse);
    });
  });

  group('Geometrías inválidas o no soportadas', () {
    test('tipos no soportados devuelven false', () {
      for (final type in ['Point', 'LineString', 'GeometryCollection', '']) {
        expect(
          geoJsonGeometryContainsPoint(
            type: type,
            coordinates: _squareWithHole,
            longitude: 1,
            latitude: 1,
          ),
          isFalse,
          reason: type,
        );
      }
    });

    test('coordenadas nulas o con forma incorrecta devuelven false', () {
      expect(_polygon(null, 1, 1), isFalse);
      expect(_polygon('no es lista', 1, 1), isFalse);
      expect(_polygon(<Object?>[], 1, 1), isFalse);
      expect(_polygon(<Object?>[<Object?>[]], 1, 1), isFalse);
    });

    test('anillo con menos de tres posiciones distintas devuelve false', () {
      expect(
        _polygon(
          [
            [
              [0, 0],
              [1, 1],
            ],
          ],
          0.5,
          0.5,
        ),
        isFalse,
      );
    });

    test('posición con valores no numéricos o no finitos devuelve false', () {
      expect(
        _polygon(
          [
            [
              ['a', 0],
              [10, 0],
              [10, 10],
              [0, 10],
            ],
          ],
          5,
          5,
        ),
        isFalse,
      );
      expect(
        _polygon(
          [
            [
              [0, 0],
              [double.nan, 0],
              [10, 10],
              [0, 10],
            ],
          ],
          5,
          5,
        ),
        isFalse,
      );
    });

    test('un agujero inválido invalida el polígono completo', () {
      final broken = <Object?>[
        _squareWithHole.first,
        [
          [3, 3],
          [4, 4],
        ],
      ];
      expect(_polygon(broken, 1, 1), isFalse);
    });

    test('coordenadas de consulta no finitas devuelven false', () {
      expect(_polygon(_squareWithHole, double.nan, 1), isFalse);
      expect(_polygon(_squareWithHole, 1, double.infinity), isFalse);
    });

    test('un anillo sin cierre explícito se trata como cerrado', () {
      final open = <Object?>[
        [
          [0, 0],
          [10, 0],
          [10, 10],
          [0, 10],
        ],
      ];
      expect(_polygon(open, 5, 5), isTrue);
      expect(_polygon(open, 15, 5), isFalse);
    });
  });

  group('Casos reales de San Luis', () {
    final file = File('test/fixtures/san_luis_hit_cases.geojson');
    final collection =
        jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    final features = (collection['features'] as List<Object?>)
        .cast<Map<String, Object?>>();

    Map<String, Object?> feature(String clave) => features.singleWhere(
      (f) => (f['properties'] as Map<String, Object?>)['CLAVE'] == clave,
    );

    bool contains(String clave, double lon, double lat) {
      final geometry = feature(clave)['geometry'] as Map<String, Object?>;
      return geoJsonGeometryContainsPoint(
        type: geometry['type']! as String,
        coordinates: geometry['coordinates'],
        longitude: lon,
        latitude: lat,
      );
    }

    test('Buena Esperanza|1 se acepta y Buena Esperanza|182 no', () {
      // Punto de prueba calculado como interior de BE|1 (ST_PointOnSurface).
      const lon = -65.6082683587989;
      const lat = -34.0496863682972;
      expect(contains('Buena Esperanza|1', lon, lat), isTrue);
      // El punto queda dentro de un agujero de BE|182: no debe seleccionarla.
      expect(contains('Buena Esperanza|182', lon, lat), isFalse);
    });

    test('vértice de Buena Esperanza|1 pertenece a BE|1 (borde)', () {
      final geometry = feature('Buena Esperanza|1')['geometry'] as Map;
      final ring = (geometry['coordinates'] as List).first as List;
      final vertex = ring.first as List;
      expect(
        contains(
          'Buena Esperanza|1',
          (vertex[0] as num).toDouble(),
          (vertex[1] as num).toDouble(),
        ),
        isTrue,
      );
    });

    test(
      'punto dentro del exterior de BE|182 fuera de sus agujeros pertenece',
      () {
        // Recorre una cuadrícula dentro del rango de BE|182 hasta encontrar un
        // punto que esté en el exterior y fuera de cualquier agujero.
        const minLon = -65.654;
        const maxLon = -65.565;
        const minLat = -34.090;
        const maxLat = -34.015;
        var found = false;
        outer:
        for (var i = 0; i <= 60; i++) {
          for (var j = 0; j <= 60; j++) {
            final lon = minLon + (maxLon - minLon) * i / 60;
            final lat = minLat + (maxLat - minLat) * j / 60;
            if (contains('Buena Esperanza|182', lon, lat)) {
              found = true;
              // Un punto válido de BE|182 no debe ser BE|1.
              expect(contains('Buena Esperanza|1', lon, lat), isFalse);
              break outer;
            }
          }
        }
        expect(found, isTrue);
      },
    );

    test('Embalse Villa General Roca|248 y Villa Mercedes|282 se separan', () {
      const vgrLon = -66.432084554364;
      const vgrLat = -32.6804574397252;
      const vmLon = -65.8893767668208;
      const vmLat = -33.3029809272288;
      expect(contains('Villa General Roca|248', vgrLon, vgrLat), isTrue);
      expect(contains('Villa Mercedes|282', vgrLon, vgrLat), isFalse);
      expect(contains('Villa Mercedes|282', vmLon, vmLat), isTrue);
      expect(contains('Villa General Roca|248', vmLon, vmLat), isFalse);
    });

    test('Arizona LV3 VIIes (211) y VIes (280) se separan', () {
      const lon211 = -65.7019517781164;
      const lat211 = -35.9400448608421;
      const lon280 = -65.5054436530938;
      const lat280 = -35.9097857038396;
      expect(contains('Arizona|211', lon211, lat211), isTrue);
      expect(contains('Arizona|280', lon211, lat211), isFalse);
      expect(contains('Arizona|280', lon280, lat280), isTrue);
      expect(contains('Arizona|211', lon280, lat280), isFalse);
    });
  });
}

// Selección entre candidatos nativos (función pura usada por el motor).
SoilHitCandidate _candidate({
  bool known = true,
  bool validates = false,
  bool hasGeometry = true,
  Object? coordinates,
}) => SoilHitCandidate(
  sourceKnown: known,
  validatesHitGeometry: validates,
  hasGeometry: hasGeometry,
  type: 'Polygon',
  coordinates: coordinates ?? _squareWithHole,
);

void _selectionGroup() {
  group('selectSoilHitIndex', () {
    test('sin fuentes validadas conserva el primer candidato', () {
      final index = selectSoilHitIndex(
        [
          _candidate(validates: false, coordinates: _squareWithHole),
          _candidate(validates: false),
        ],
        anySourceValidates: false,
        longitude: 5,
        latitude: 5,
      );
      expect(index, 0);
    });

    test('sin fuentes validadas y lista vacía devuelve null', () {
      expect(
        selectSoilHitIndex(
          const [],
          anySourceValidates: false,
          longitude: 0,
          latitude: 0,
        ),
        isNull,
      );
    });

    test('con validación, descarta el candidato que solo contiene el punto en su agujero', () {
      // Primer candidato: cuadrado con agujero; el punto (5,5) está en el
      // agujero. Segundo candidato: otro polígono que sí contiene el punto.
      final index = selectSoilHitIndex(
        [
          _candidate(validates: true, coordinates: _squareWithHole),
          _candidate(
            validates: true,
            coordinates: [
              [
                [4, 4],
                [6, 4],
                [6, 6],
                [4, 6],
                [4, 4],
              ],
            ],
          ),
        ],
        anySourceValidates: true,
        longitude: 5,
        latitude: 5,
      );
      expect(index, 1);
    });

    test('ningún candidato contiene el punto devuelve null', () {
      final index = selectSoilHitIndex(
        [_candidate(validates: true)],
        anySourceValidates: true,
        longitude: 5,
        latitude: 5,
      );
      expect(index, isNull);
    });

    test('un candidato sin validación se acepta tal cual', () {
      final index = selectSoilHitIndex(
        [_candidate(validates: false)],
        anySourceValidates: true,
        longitude: 5,
        latitude: 5,
      );
      expect(index, 0);
    });

    test('fuente desconocida o sin geometría detiene la búsqueda con null', () {
      expect(
        selectSoilHitIndex(
          [_candidate(known: false), _candidate(validates: true, coordinates: _squareWithHole)],
          anySourceValidates: true,
          longitude: 1,
          latitude: 1,
        ),
        isNull,
      );
      expect(
        selectSoilHitIndex(
          [_candidate(hasGeometry: false)],
          anySourceValidates: true,
          longitude: 1,
          latitude: 1,
        ),
        isNull,
      );
    });
  });
}
