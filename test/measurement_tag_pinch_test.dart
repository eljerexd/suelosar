import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/gis/measurement_tag_pinch.dart';

void main() {
  group('MeasurementTagPinchTracker', () {
    test('dedos separados aumentan el zoom y el focal es el punto medio', () {
      final tracker = MeasurementTagPinchTracker();
      expect(tracker.pointerDown(1, const Offset(100, 100), 10), isNull);
      expect(tracker.pointerDown(2, const Offset(200, 100), 10), isNotNull);

      final update = tracker.pointerMove(2, const Offset(300, 100));

      expect(update, isNotNull);
      // distancia pasó de 100 a 200: factor 2 => +1 nivel de zoom.
      expect(update!.zoom, closeTo(11, 1e-9));
      expect(update.focal.dx, closeTo(200, 1e-9));
      expect(update.focal.dy, closeTo(100, 1e-9));
    });

    test('dedos juntos alejan el zoom', () {
      final tracker = MeasurementTagPinchTracker();
      tracker.pointerDown(1, const Offset(100, 100), 10);
      tracker.pointerDown(2, const Offset(200, 100), 10);

      final update = tracker.pointerMove(2, const Offset(150, 100));

      expect(update, isNotNull);
      // distancia pasó de 100 a 50: factor 1/2 => -1 nivel de zoom.
      expect(update!.zoom, closeTo(9, 1e-9));
    });

    test('el zoom es absoluto: no se acumula entre movimientos', () {
      final tracker = MeasurementTagPinchTracker();
      tracker.pointerDown(1, const Offset(0, 0), 8);
      tracker.pointerDown(2, const Offset(100, 0), 8);

      tracker.pointerMove(2, const Offset(200, 0));
      final update = tracker.pointerMove(2, const Offset(200, 0));

      expect(update!.zoom, closeTo(9, 1e-9));
    });

    test('un solo dedo no produce pinch y no marca pinchSeen', () {
      final tracker = MeasurementTagPinchTracker();

      expect(tracker.pointerDown(1, const Offset(10, 10), 9), isNull);
      expect(tracker.pointerMove(1, const Offset(50, 10)), isNull);
      expect(tracker.pinchSeen, isFalse);
    });

    test('pinch sobre el tag marca pinchSeen para suprimir el tap', () {
      final tracker = MeasurementTagPinchTracker();
      tracker.pointerDown(1, const Offset(10, 10), 9);
      tracker.pointerDown(2, const Offset(60, 10), 9);

      expect(tracker.pinchSeen, isTrue);
    });

    test('al levantar los dedos no quedan punteros ni estado de gesto', () {
      final tracker = MeasurementTagPinchTracker();
      tracker.pointerDown(1, const Offset(0, 0), 9);
      tracker.pointerDown(2, const Offset(100, 0), 9);
      tracker.pointerMove(2, const Offset(150, 0));

      tracker.pointerUp(1);
      tracker.pointerCancel(2);

      expect(tracker.pointerCount, 0);
      expect(tracker.pointerMove(2, const Offset(300, 0)), isNull);

      // Un tap nuevo, posterior al pinch, vuelve a ser un tap normal.
      expect(tracker.pointerDown(3, const Offset(5, 5), 9), isNull);
      expect(tracker.pinchSeen, isFalse);
      tracker.pointerUp(3);
      expect(tracker.pointerCount, 0);
    });

    test('un dedo que levanta a mitad de pinch corta el zoom', () {
      final tracker = MeasurementTagPinchTracker();
      tracker.pointerDown(1, const Offset(0, 0), 9);
      tracker.pointerDown(2, const Offset(100, 0), 9);
      tracker.pointerUp(1);

      expect(tracker.pointerMove(2, const Offset(300, 0)), isNull);
    });

    test('con tres dedos el gesto se ignora hasta que se levantan todos', () {
      final tracker = MeasurementTagPinchTracker();
      tracker.pointerDown(1, const Offset(0, 0), 9);
      tracker.pointerDown(2, const Offset(100, 0), 9);
      tracker.pointerDown(3, const Offset(50, 50), 9);

      expect(tracker.pointerMove(2, const Offset(300, 0)), isNull);

      tracker.pointerUp(1);
      tracker.pointerUp(2);
      tracker.pointerUp(3);
      expect(tracker.pointerCount, 0);
      expect(tracker.pinchSeen, isTrue);
    });

    test('un puntero desconocido no produce actualizaciones', () {
      final tracker = MeasurementTagPinchTracker();
      tracker.pointerDown(1, const Offset(0, 0), 9);
      tracker.pointerDown(2, const Offset(100, 0), 9);

      expect(tracker.pointerMove(42, const Offset(300, 0)), isNull);
    });
  });
}
