# Arquitectura GIS vigente: MapLibre dentro de Flutter

**Estado:** VERIFIED (código e historial Git; el estado de producción lo aporta el usuario)
**Última verificación:** 2026-12-21
**Ámbito:** `main` (`7388ea4`), `beta` (`a6f0b0a`) y árbol de trabajo de `beta`

**MapLibre ya está implementado y es el motor cartográfico de producción de SuelosAR.** No hay
una migración pendiente. Las tareas del mapa son mantenimiento, optimización y evolución.

*Fuente de "en producción desde hace tiempo": aclaración del usuario del 21/12/2026. No se
inspeccionaron los paquetes publicados.*

## Objetivo que hay que conservar

MapLibre se incorporó para resolver el bajo rendimiento de renderizado de FlutterMap con grandes
cantidades de polígonos y mejorar la fluidez del mapa (motivo indicado por el usuario). No se
encontró en el repositorio una medición comparativa entre ambos motores: **PENDING**.

## Conceptos

| Concepto | Qué es |
|---|---|
| **Flutter** | Framework de la aplicación: interfaz, estado, navegación y lógica. |
| **MapLibre Native** | Motor de renderizado, integrado mediante `maplibre` y `maplibre_native` (`0.4.0-pre.1`), que usan `ffi`, `jni` y `maplibre_native_ffi`. |
| **FlutterMap** | Motor alternativo, sobre el paquete `flutter_map` (`^8.3.1`). Compatibilidad. |
| **SoilMapEngine** | Interfaz Dart entre la pantalla y el motor. |
| **MapLibreEngine / FlutterMapEngine** | Sus dos implementaciones. |
| **GisRepository** | Interfaz de datos (`initialize`, `loadTile`, `close`). `PmTilesGisRepository` lee PMTiles/MVT y cachea; `MultiCoverageRepository` combina provincias. |

```mermaid
flowchart TD
  APP[Aplicación Flutter] --> UI[GisMapScreen: estado, búsqueda, fichas, mediciones]
  UI --> REPO[MultiCoverageRepository y PmTilesGisRepository]
  REPO --> PM[(PMTiles locales)]
  UI --> API[SoilMapEngine]
  API --> ML[MapLibreEngine: producción]
  API -.compatibilidad.-> FM[FlutterMapEngine]
  ML --> SRV[Servidor de tiles en 127.0.0.1]
  SRV --> PM
  SRV --> NAT[MapLibre Native]
  ML --> NAT
```

## Qué hace cada parte

| Responsabilidad | Con MapLibre (producción) | Con FlutterMap (compatibilidad) |
|---|---|---|
| Dibujar polígonos | Nativo, desde fuentes vectoriales | Dart arma capas como `children` |
| Lectura de PMTiles | El motor abre los archivos y los sirve por HTTP local | `PmTilesGisRepository` |
| Decodificar tiles en Dart | **También**, para búsqueda, fichas y alternativa | Sí |
| Selección al tocar | `featuresAtPoint`, conciliado con el tile decodificado en Dart | `_findFeatureAt` sobre la geometría |
| Índice de búsqueda de series y unidades | Dart, a partir de los polígonos cargados | Igual |
| Distancia y área | Dart calcula; el motor dibuja | Dart |
| Marcadores, ubicación, mediciones guardadas | Fuentes GeoJSON nativas que Dart actualiza | Capas Flutter |
| Etiquetas y mapa de referencia | Datos en Dart; imágenes de texto generadas en Dart | Widgets Flutter |
| Fichas, series, PDF, favoritos | Dart | Dart |

MapLibre y la lógica Dart leen **los mismos archivos PMTiles**, con lectores separados: el
repositorio entrega las rutas (`getNativeMapSources`) y la pantalla concilia el toque nativo con
el polígono decodificado (`_canonicalFeatureForNativeHit`).

## Cómo se comunican Flutter y MapLibre

1. `MapLibreEngine.buildMapSurface` inserta `ml.MapLibreMap` en el árbol Flutter, con overlays.
2. Dart → nativo: `MapController` y `StyleController` (cámara, fuentes, capas, filtros, imágenes).
3. Nativo → Dart: `onMapCreated`, `onStyleLoaded`, `onEvent` y `featuresAtPoint`.
4. Tiles: `http://127.0.0.1:<puerto>/<fuente>/{z}/{x}/{y}.pbf`, atendido por Dart. No sale a Internet.

## Ramas

| | `main` (`7388ea4`, 14/12, tag `v1.8.1+35`) | `beta` (`a6f0b0a`, 18/12) |
|---|---|---|
| Motores y selector | Ambos motores y `gis_renderer_selection.dart` | Mismo selector. Desde DEC-013 el árbol de trabajo de `beta` difiere de `main` en batch y script (sin commit) |
| Define en los tres batch | Sí | Sí |
| Diferencia | — | Un commit: San Luis (geometría de selección en `maplibre_engine.dart`, `soil_hit_geometry.dart`, `gis_repository.dart`, pantalla y coberturas) |

`beta` es `main` más ese commit (`main` no tiene commits propios). Además, el árbol de `beta` tiene
cambios de San Luis sin commitear. `origin/main` y `origin/beta` locales apuntan a `7388ea4`
(no se hizo `fetch`).

Historia: `v1.8.0` (`ec42ff9`) ya activaba MapLibre en los batch de Android, pero **no** en
`build_windows.bat`; en `main` los tres lo activan.

## Selección por configuración y fallback en ejecución

Selección (define leído en `gis_map_screen.dart`): sin `SUelosAR_MAPLIBRE_NATIVE=true` se usa
FlutterMap; con él, MapLibre. Gradle y CMake no eligen el motor, pero **rechazan** un build que
no lo declare: `checkMapLibreDefine*` en `android/app/build.gradle.kts` (`prod`, `beta`, `web`) y
`windows/check_maplibre_define.cmake`. Release exige `true`; Debug y Profile admiten `false` para
probar FlutterMap. El fallback por hardware (equipo sin Vulkan) no cambia.

Fallback en ejecución: en Windows, si falla la prueba de Vulkan, FlutterMap con aviso único; en
cualquier plataforma, si MapLibre falla al inicializar (`_switchToFlutterMap`).

| Forma de compilar o ejecutar | Motor |
|---|---|
| `build_android.bat`, `build_googleplay.bat`, script `-Flavor prod` | MapLibre |
| `build_windows.bat` | MapLibre; FlutterMap si falla Vulkan |
| `flutter build apk --flavor web` del `README.md` | MapLibre |
| `hostedQa`, `hostedQaSync` (entradas de QA sin mapa) | No aplica |
| `.vscode/launch.json` (incluidas "SuelosAR Beta" y "Alpha") | MapLibre |
| `scripts/build_android_release.ps1 -Flavor beta` | MapLibre |
| Cualquier compilación sin el define | FlutterMap |

La **rama** `beta` no es el **flavor** `beta`.

## Estados

| Nivel | Situación |
|---|---|
| Implementado | Sí, en `main` y `beta` |
| En producción | Sí (usuario) |
| Validado en paquetes | No se inspeccionó ningún paquete publicado. Windows local del 18/12: MapLibre |
| Validado en dispositivos | No verificado en esta revisión |

Los APK locales del 15/12 sin MapLibre son un antecedente ([KI-11](../known_issues/KNOWN_ISSUES.md)).

## No verificado

- Funcionamiento en ejecución, incluido el fallback, y rendimiento actual.
- Contenido de los paquetes publicados.
- El interior de los paquetes nativos (hilos, caché, GPU).
- El origen de los datos de la búsqueda de localidades.
- Vigencia del problema de etiquetas de localidades en MapLibre ([KI-01](../known_issues/KNOWN_ISSUES.md)).

## Antecedentes históricos

Describen momentos anteriores; no usarlos como estado actual.

| Documento | Fecha y alcance |
|---|---|
| [ARQUITECTURA_GIS_MAPLIBRE_1_8_ES.md](../../docs/ARQUITECTURA_GIS_MAPLIBRE_1_8_ES.md) | 08/11, `main` `ec42ff9`, versión 1.8.0+22 |
| [AUDITORIA_DOCUMENTACION_1_8_20261108_ES.md](../../docs/AUDITORIA_DOCUMENTACION_1_8_20261108_ES.md) | 08/11, auditoría documental |
| [maplibre_native_alpha_acceptance_20261104.md](../../docs/maplibre_native_alpha_acceptance_20261104.md) | 04/11, alpha previa a 1.8.0 |
| [GIS_RENDER_OPTIMIZATION_20261103_ES.md](../../docs/GIS_RENDER_OPTIMIZATION_20261103_ES.md) | 03/11, render FlutterMap |
| `AGENTS.md`, "Antecedente histórico: plan de migración por etapas" | Plan previo a 1.8.0 |

Commits de la incorporación: `2fa0161` (19/08, motor paralelo), `ae16b75` (08/09, se quitó el
experimental), `6860fda` (06/11, reintegrado).

## Arrastre de mediciones (2026-12-22)

El motor nativo aplica cada geometría de forma asíncrona. Mientras se arrastra un vértice (y 200 ms después de soltarlo), Flutter dibuja líneas, relleno y círculos con `MeasurementDragOverlay`, y el motor recibe `geometryDrawnByCaller` para no dibujarlos. La detección del toque no cambia. FlutterMap no se ve afectado.
