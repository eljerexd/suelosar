# PMTiles: archivos, distribución y pipeline

**Estado:** VERIFIED (archivos locales y configuración)
**Última verificación:** 2026-12-21
**Ámbito:** `assets/maps/`, `pubspec.yaml`, `windows/CMakeLists.txt`, `android/`

## Archivos

Capa MVT `soil_polygons`, zoom 4–14 declarado en la app. Cada archivo tiene un `.sha256`; los
cuatro coincidían con su archivo al verificar.

| Provincia | Archivo en `assets/maps/` | Bytes locales | Versionado en Git |
|---|---|---:|---|
| Buenos Aires | `soil_polygons.pmtiles` | 164.000.486 | **No (ignorado)** |
| Santa Fe | `santa_fe_soil_polygons.pmtiles` | 65.985.455 | Sí |
| Córdoba | `cordoba_soil_polygons.pmtiles` | 77.400.595 | Sí |
| San Luis | `san_luis_soil_polygons.pmtiles` | 13.189.246 | Sí |

Un clon nuevo no trae el PMTiles de Buenos Aires. El tamaño que muestra la interfaz para esa
provincia (164.012.142, fijo en `lib/gis/province_config.dart` y en `lib/gis/buenos_aires_pmtiles_delivery.dart`) no coincide con el archivo local.

## Distribución

Hay tres formas de empaquetado Android que no deben confundirse.

| Provincia | AAB `prod` (`build_googleplay.bat`) | APK `prodRelease` (`build_android.bat`) | APK `web` | Windows |
|---|---|---|---|---|
| Buenos Aires | Módulo bajo demanda `buenosAiresPmtiles` | **Dentro del APK** | Dentro del APK | `data/buenos_aires_pmtiles` (ver anomalía) |
| Santa Fe | Módulo bajo demanda `santaFePmtiles` | **Dentro del APK** | Dentro del APK | `data/santa_fe_pmtiles` (ver anomalía) |
| Córdoba | Módulo bajo demanda `cordobaPmtiles` | **Dentro del APK** | Dentro del APK | `data/cordoba_pmtiles` (ver anomalía) |
| San Luis | Módulo bajo demanda `sanLuisPmtiles` | Dentro del APK | Dentro del APK | `data/san_luis_pmtiles` |

- **AAB:** el reparto en módulos sale de la configuración (`pubspec.yaml` `deferred-components`,
  `dynamicFeatures`, `<dist:on-demand />` en cada manifiesto). No hay ningún AAB local: **no se
  inspeccionó un AAB generado**. La descarga necesita Play y conexión la primera vez.
- **APK `prodRelease`:** verificado abriendo `build/app/outputs/flutter-apk/app-prod-release.apk`
  (archivo del 15/12): contiene los PMTiles de Buenos Aires, Santa Fe y Córdoba y sus `.sha256`
  en `assets/flutter_assets/assets/maps/`. Los APK `beta`, `hostedQa`, `hostedQaSync` y `web` también.
  Es anterior a la incorporación de San Luis (18/12), por eso no la incluye.
- **Módulos bajo demanda:** `usesOnDemandPmtilesDelivery` (`lib/gis/pmtiles_delivery.dart`) es
  verdadero en todo Android salvo `web`, **también en el APK `prodRelease`**. La disponibilidad se
  comprueba leyendo el `.sha256` como asset (`buenos_aires_pmtiles_delivery.dart`). *Inferencia:*
  en ese APK el mapa figura como disponible sin descarga y "eliminarlo" no libera espacio. No se
  probó en un dispositivo.
- `fusing include="true"`: los módulos se incluyen en APK fusionados.
- Las instalaciones de módulos distintos se serializan (`lib/gis/pmtiles_delivery_channel.dart`).

## Anomalía en Windows: PMTiles duplicados (pendiente de investigación)

En `build/windows/x64/runner/Release/data/`, Buenos Aires (164.000.486 bytes), Santa Fe
(65.985.455) y Córdoba (77.400.595) aparecen **dos veces**: en `<provincia>_pmtiles/` y en
`flutter_assets/assets/maps/`. San Luis aparece una sola.

- **Verificado:** `windows/CMakeLists.txt` instala las copias de `<provincia>_pmtiles/`; para las
  provincias con entrega bajo demanda, el cargador del mapa fuera de Android lee de ahí
  (`repositoryBuilder` en `lib/gis/gis_map_screen.dart`).
- *Inferencia:* la herramienta de Flutter también copia a `flutter_assets` los assets de
  `deferred-components` en escritorio. `SetupSuelosAR.iss` copia la carpeta completa sin
  exclusiones, así que un Setup probablemente incluya ambas (unos 307 MB repetidos).
- **No comprobado:** el contenido de un instalador ni de una instalación, el origen de la copia
  (podría quedar de compilaciones anteriores) ni si algo más lee la de `flutter_assets`.
- No se modificó ni reconstruyó ningún paquete.

## Pipeline

- `docker/build_map.sh` + `docker/docker-compose.yml`: shapefile de `docker/input/` a PMTiles con
  cuatro niveles de detalle. Ver `docker/README.md` y `docker/PERFORMANCE.md`.
  **Ambos scripts tienen cambios sin commitear**, y el README describe el caso de Buenos Aires.
- `tool/optimize_buenos_aires_pmtiles.dart`: segunda etapa que elimina atributos no usados.

## Pendiente

Cómo se generaron exactamente los PMTiles actuales de Buenos Aires (ampliado), Santa Fe,
Córdoba y San Luis: no hay un procedimiento reproducible en esta rama para todos.
