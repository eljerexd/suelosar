# Auditoría de documentación — SuelosAR 1.8.0+22

Fecha: 2026-11-08

## Estado verificado

- Raíz inspeccionada: `C:\Users\jerem\suelosar`.
- Rama: `main`; HEAD: `ec42ff92cf82937b1f812319d9bb8d62c6554e52` (`merge: promote MapLibre SuelosAR 1.8.0+22 to main`).
- Tag local `v1.8.0` apunta a ese release; el manifiesto declara `1.8.0+22` y el identificador Android es `ar.com.suelosar`.
- La auditoría fue documental. No se construyó la aplicación ni se ejecutaron Flutter tests, análisis, emuladores o dispositivos.
- Al inicio había cinco registrants generados de Linux/macOS/Windows modificados y 20.799 archivos sin seguimiento, mayormente cachés y artefactos de evidencia. Se preservaron sin leer secretos, limpiar ni alterar. Los cambios de documentación anteriores también se preservaron.

## Alcance del inventario Markdown

El inventario recursivo previo a los cuatro documentos nuevos encontró 68 archivos Markdown. Se clasificaron 27 documentos del proyecto y 41 archivos generados, de proveedor, de caché, temporales o de worktrees anidados. La clasificación no autoriza a borrar o editar esos 41.

Los 27 documentos de proyecto inspeccionados son:

- `AGENTS.md`
- `CLAUDE.md`
- `PROJECT.md`
- `README.md`
- `data/provinces/buenos_aires/output/report.md`
- `data/provinces/cordoba/output/report.md`
- `data/provinces/cordoba/source/COVERAGE_AFTER_WEB_SEARCH.md`
- `data/provinces/cordoba/source/MISSING_SERIES.md`
- `data/provinces/cordoba/source/pdf/idecor_series_100mil_new/SOURCES.md`
- `data/provinces/cordoba/source/SERIES_TO_SHEETS.md`
- `data/provinces/cordoba/source/SHEET_INVENTORY.md`
- `data/provinces/cordoba/source/SOURCES.md`
- `data/provinces/cordoba/work/UNRESOLVED_40_SEARCH.md`
- `data/provinces/santa_fe/output/report.md`
- `docker/input/README.md`
- `docker/PERFORMANCE.md`
- `docker/README.md`
- `docs/analytics_and_crashlytics.md`
- `docs/GIS_RENDER_OPTIMIZATION_20261103_ES.md`
- `docs/LOCAL_GIS_RELEASE_BENCHMARK.md`
- `docs/maplibre_native_alpha_acceptance_20261104.md`
- `docs/synchronization_phase3.md`
- `docs/synchronization_phase5.md`
- `docs/synchronization_phase6.md`
- `docs/WINDOWS_UPDATE_PHASE1.md`
- `docs/WINDOWS_UPDATE_PHASE2A.md`
- `ios/Runner/Assets.xcassets/LaunchImage.imageset/README.md`

The remaining 41 at audit time were grouped as 11 nested `.claude/worktrees` copies, 9 Dart hooks-runner package documents, 1 `.widget_preview` README, 11 Windows build/vendor documents, 8 `node_modules` documents, and 1 temporary soil-metadata extraction report. None was modified.

## Cambios documentales

Se añadieron secciones de estado actual al final de `README.md`, `CLAUDE.md` y `AGENTS.md`; un addendum de estado en `PROJECT.md`; y tres guías nuevas. El README conserva su introducción genérica de plantilla y ahora aclara que la sección 1.8 describe el producto vigente:

- `docs/ARQUITECTURA_GIS_MAPLIBRE_1_8_ES.md`
- `docs/ANDROID_RELEASE_MAP_DATA_1_8_ES.md`
- `docs/DESARROLLO_Y_PRUEBAS_1_8_ES.md`

Se agregaron notas de alcance histórico al final de `docs/GIS_RENDER_OPTIMIZATION_20261103_ES.md`, `docs/WINDOWS_UPDATE_PHASE1.md` y `docs/WINDOWS_UPDATE_PHASE2A.md`. No se reemplazaron reportes, hallazgos de Córdoba, archivos JSON ni contenido histórico. La aceptación de MapLibre conserva su carácter histórico/pre-release.

`PROJECT.md` tenía objetivos futuros y descripción de estado anteriores. El addendum inicial aclara que son un snapshot histórico; se mantiene el texto previo y las nuevas guías explican el estado vigente. `CLAUDE.md` conserva sus instrucciones antiguas, pero el nuevo bloque 1.8 declara cuáles han quedado superadas por el release.

## Hechos de arquitectura incluidos

- `lib/gis/gis_map_screen.dart` selecciona MapLibre mediante `SUelosAR_MAPLIBRE_NATIVE`; sin el define usa FlutterMap. Las entradas Android de producción pasan el define; la variante beta y Windows no lo pasan por defecto. Windows MapLibre Release no quedó validado en esta auditoría.
- Las dependencias resueltas incluyen `maplibre 0.4.0-pre.1`, `flutter_map ^8.3.1`, `pmtiles 2.0.0` y `vector_tile 4.0.0`.
- La abstracción `SoilMapEngine` permite el engine nativo y el fallback FlutterMap. El engine MapLibre lee archivos PMTiles mediante un servidor loopback local; el camino Dart de PMTiles/MVT sigue disponible para datos, búsqueda y fallback. Por ello no se afirma que el decode Dart haya desaparecido.
- Las tres provincias tienen módulos Android de asset delivery; la cola actual serializa instalaciones entre módulos distintos. El flavor `web` es APK standalone con datos locales empaquetados, no un módulo Play bajo demanda.
- Los datos ya disponibles localmente permiten uso offline; la primera descarga de un módulo Play Feature Delivery necesita conectividad.
- La app ID verificada es la identidad de paquete, no evidencia de publicación. No se afirma que el AAB 1.8.0+22 haya sido cargado a Play.
- La etiqueta de localidades sigue siendo una limitación que requiere validación independiente; esta actualización de documentación no la declara resuelta.

## Release y pruebas

Las guías describen los comandos rastreados en `build_android.bat`, `build_googleplay.bat`, `scripts/build_android_release.ps1` y `build_windows.bat`. El script de PowerShell compila APK; el batch de Google Play compila AAB. No se imprimió ni se inspeccionó el contenido de `android/key.properties` o `.vscode/supabase.env.json`.

`bundletool` no está instalado localmente. La guía incluye el flujo y comandos estándar, basados en la [documentación oficial de Android bundletool](https://developer.android.com/tools/bundletool); no se ejecutaron. La presencia de pruebas de integración de MapLibre se documenta como cobertura disponible, no como evidencia de que hayan pasado en esta tarea.

## Validación y límites

La validación final de esta actualización es documental: `git diff --check` terminó con código 0; el chequeo de enlaces Markdown locales y cercas de código terminó con código 0. No se inicia build ni suite de Flutter conforme al alcance de documentación. Los registrants generados y archivos sin seguimiento preexistentes no se incluyen en los cambios de esta actualización.

Durante la validación apareció una modificación en `.gitignore` que añade la exclusión `/tool/prerequisites/vc_redist.x64.exe`; el diff se inspeccionó y se dejó intacto porque no pertenece a esta actualización documental. Los registrants generados modificados y el gran conjunto de archivos sin seguimiento también se preservaron.

Límites pendientes: no se confirmó estado de publicación en Play; no se probó MapLibre Windows Release; el comportamiento de etiquetas de localidades necesita verificación de aplicación. Los documentos con mediciones FlutterMap/1.7 siguen describiendo su fecha y entorno, no se reinterpretan como datos del release actual.
