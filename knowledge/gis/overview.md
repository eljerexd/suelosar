# GIS: motor y visor

**Estado:** VERIFIED (lectura de código; no se ejecutó la aplicación)
**Última verificación:** 2026-12-21
**Ámbito:** `lib/gis/`

## Organización

| Pieza | Archivos |
|---|---|
| Pantalla y herramientas | `lib/gis/gis_map_screen.dart` (muy grande; concentra UI y estado) |
| Contrato de motor | `lib/gis/engine/soil_map_engine.dart` |
| MapLibre | `lib/gis/engine/maplibre_engine.dart` y `maplibre_*.dart` |
| FlutterMap | `lib/gis/engine/flutter_map_engine.dart` |
| Datos PMTiles/MVT y caché | `lib/gis/gis_repository.dart` (**protegido**) |
| Varias provincias a la vez | `lib/gis/multi_coverage_repository.dart`, `lib/gis/map_coverage.dart`, `lib/gis/province_config.dart` |
| Mediciones | `lib/gis/measurement_*.dart` |
| GPS | `lib/gis/gis_location_service.dart` |

`MapCoverage.all` registra, en orden, Buenos Aires (predeterminada), Santa Fe, Córdoba y San Luis.

## Selección de renderer

`lib/gis/engine/gis_renderer_selection.dart` y `gis_map_screen.dart`:

1. MapLibre solo si se compila con `--dart-define=SUelosAR_MAPLIBRE_NATIVE=true`
   (la mayúscula/minúscula del nombre es la del código). Sin el define: FlutterMap.
2. En Windows, además, debe poder crearse un contexto Vulkan; si falla, FlutterMap.
3. No hay selector visible para el usuario.

Los tres batch (`build_windows.bat`, `build_android.bat`, `build_googleplay.bat`) pasan el
define. `scripts/build_android_release.ps1` lo pasa solo para `prod`.

## MapLibre

Sirve los tiles desde los PMTiles locales mediante un servidor HTTP en `127.0.0.1`. La
decodificación en Dart sigue activa para búsqueda, fichas y el fallback
(`docs/ARQUITECTURA_GIS_MAPLIBRE_1_8_ES.md`).

## Selección, búsqueda y capas

- La ficha se abre al tocar un polígono; MapLibre usa `featuresAtPoint`.
- San Luis además valida el toque contra la geometría
  (`validatesHitGeometry`, `lib/gis/engine/soil_hit_geometry.dart`).
- Búsqueda por localidad, unidad y serie (según lo que cada provincia tenga).
- Capas conmutables: polígonos y mapa de referencia. La referencia va detrás de los polígonos
  y no participa en la selección (regla de `AGENTS.md`).

## Restricciones

- No modificar PMTiles, caché, MVT, hit testing ni LOD sin bug demostrado o mejora medida.
- El fallback FlutterMap no se retira sin decisión explícita.
- Antes de cambiar algo: [procedures/before_changes.md](../procedures/before_changes.md).

## Pendiente

Paridad visual y de rendimiento entre motores; etiquetas de localidades en MapLibre
([KI-01](../known_issues/KNOWN_ISSUES.md)).

## Qué motor usa cada plataforma (C-14, verificado el 21/12)

El motor **no depende solo de la plataforma**: depende de si el binario se compiló con
`SUelosAR_MAPLIBRE_NATIVE=true`.

| Entrada de build | Define | Motor |
|---|---|---|
| `build_googleplay.bat` (AAB `prod`) | Sí | MapLibre |
| `build_android.bat` (APK `prodRelease`) | Sí | MapLibre |
| `scripts/build_android_release.ps1 -Flavor prod` / `beta` | Sí | MapLibre |
| `build_windows.bat` | Sí | MapLibre; FlutterMap si falla Vulkan |
| `.vscode/launch.json` (incluidas "SuelosAR Beta" y "Alpha", flavor `beta`) | Sí | MapLibre |
| `flutter build`/`run` sin el define | No | Se rechaza en Android (`prod`, `beta`, `web`) y Windows (DEC-013) |

En ejecución, un fallo de inicialización de MapLibre cambia a FlutterMap (`gis_map_screen.dart`).

### Binarios locales inspeccionados

- **APK Release de los cinco flavors del 15/12:** compilados **sin** el define, usan
  **FlutterMap** ([causa](../known_issues/KNOWN_ISSUES.md)). Su `libapp.so` contiene el mensaje de la rama "no habilitado" y no contiene el
  código de `MapLibreEngine`. Incluyen `libmaplibre-native-c.so`, pero la biblioteca presente no
  implica que se use.
- **Windows Release del 18/12:** compilado **con** MapLibre (`data/app.so` contiene su código).

**No verificado:** qué binarios están publicados en Google Play, GitHub o instalados en
dispositivos. Para saberlo hay que inspeccionar el artefacto publicado.

iOS, Linux, macOS y Web tienen carpetas en el repositorio, sin script de producción.

## Estado ([DEC-012](../decisions/DECISIONS.md))

MapLibre es el motor de producción y está en `main` y `beta`. No hay migración pendiente; las
tareas son de mantenimiento, rendimiento y evolución. Documento central:
[architecture/gis_architecture.md](../architecture/gis_architecture.md).
