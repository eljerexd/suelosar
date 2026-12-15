import 'dart:math' as math;
import 'dart:ui' show Offset;

/// Resultado de un paso del gesto pinch sobre un tag de medición.
class MeasurementTagPinchUpdate {
  const MeasurementTagPinchUpdate({required this.focal, required this.zoom});

  /// Punto medio entre los dos dedos, en coordenadas locales del viewport.
  final Offset focal;

  /// Zoom absoluto objetivo calculado desde el inicio del pinch.
  final double zoom;
}

/// Sigue los punteros que caen sobre un tag del mapa y detecta un pinch de
/// dos dedos.
///
/// Un tag está por encima del mapa en el Stack, así que su hit-test absorbe el
/// toque y el motor del mapa no recibe el gesto. Este tracker recibe los
/// eventos desde un `Listener` que envuelve al tag (los ancestros del hit-test
/// reciben todos los eventos del puntero), calcula el zoom objetivo y el punto
/// focal, y no participa en la arena de gestos.
///
/// El zoom objetivo es absoluto (`baseZoom + log2(distancia / distanciaInicial)`),
/// así que no acumula errores entre eventos. Los límites de zoom los aplica el
/// motor en `zoomAtScreenPointTo`.
class MeasurementTagPinchTracker {
  final Map<int, Offset> _pointers = <int, Offset>{};
  double? _startDistance;
  double? _startZoom;
  bool _pinchSeen = false;
  bool _aborted = false;

  /// Verdadero si desde el primer dedo apoyado hubo al menos dos punteros.
  /// Se usa para suprimir el tap pendiente de ese mismo gesto.
  bool get pinchSeen => _pinchSeen;

  /// Cantidad de punteros activos sobre el tag.
  int get pointerCount => _pointers.length;

  /// Registra un puntero nuevo. [currentZoom] es el zoom del mapa en ese
  /// instante y se toma como referencia cuando aparece el segundo dedo.
  MeasurementTagPinchUpdate? pointerDown(
    int pointer,
    Offset position,
    double currentZoom,
  ) {
    if (_pointers.isEmpty) {
      _pinchSeen = false;
      _aborted = false;
    }
    _pointers[pointer] = position;
    if (_pointers.length >= 2) _pinchSeen = true;
    if (_pointers.length > 2) {
      // Con tres o más dedos no hay pinch bien definido: se ignora el gesto
      // hasta que se levanten todos.
      _aborted = true;
      _startDistance = null;
      _startZoom = null;
      return null;
    }
    if (_pointers.length == 2) {
      _startDistance = _distance();
      _startZoom = currentZoom;
    }
    return _update();
  }

  /// Actualiza la posición de un puntero. Devuelve el zoom objetivo solo si
  /// hay exactamente dos dedos sobre el tag.
  MeasurementTagPinchUpdate? pointerMove(int pointer, Offset position) {
    if (!_pointers.containsKey(pointer)) return null;
    _pointers[pointer] = position;
    return _update();
  }

  /// Quita un puntero al levantarlo. Limpia el estado cuando no queda un
  /// pinch activo.
  void pointerUp(int pointer) {
    _pointers.remove(pointer);
    if (_pointers.length < 2) {
      _startDistance = null;
      _startZoom = null;
    }
    if (_pointers.isEmpty) {
      _aborted = false;
    }
  }

  /// Igual que [pointerUp], para `onPointerCancel`.
  void pointerCancel(int pointer) => pointerUp(pointer);

  MeasurementTagPinchUpdate? _update() {
    final startDistance = _startDistance;
    final startZoom = _startZoom;
    if (_aborted ||
        _pointers.length != 2 ||
        startDistance == null ||
        startZoom == null) {
      return null;
    }
    final distance = _distance();
    if (startDistance <= 0 || distance <= 0 || !distance.isFinite) {
      return null;
    }
    final zoom = startZoom + math.log(distance / startDistance) / math.ln2;
    if (!zoom.isFinite) return null;
    final points = _pointers.values.toList(growable: false);
    final focal = Offset(
      (points[0].dx + points[1].dx) / 2,
      (points[0].dy + points[1].dy) / 2,
    );
    return MeasurementTagPinchUpdate(focal: focal, zoom: zoom);
  }

  double _distance() {
    final points = _pointers.values.toList(growable: false);
    if (points.length < 2) return 0;
    return (points[0] - points[1]).distance;
  }
}
