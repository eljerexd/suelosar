# Arquitectura GIS de SuelosAR 1.8.0+22

Estado verificado el 2026-11-08 contra `main` (`ec42ff9`) y el tag local
`v1.8.0`. La app Android de producción selecciona MapLibre Native. El
fallback FlutterMap se conserva y algunas variantes siguen seleccionándolo.

## Resumen

```mermaid
flowchart TD
  UI[GisMapScreen: estado, herramientas y overlays Flutter]
  API[SoilMapEngine]
  ML[MapLibreEngine]
  FM[FlutterMapEngine: fallback]
  COVER[MultiCoverageRepository]
  GIS[PmTilesGisRepository: PMTiles, MVT, caché y features]
  TILE[Servidor HTTP loopback del engine]
  NATIVE[MapLibre Native: fuentes y capas del mapa]
  REF[GeoJSON local de referencia]

  UI --> API
  API --> ML
  API --> FM
  UI --> COVER --> GIS
  ML --> TILE --> GIS
  TILE --> NATIVE
  ML --> REF --> NATIVE
```

La selección del engine se hace en `lib/gis/gis_map_screen.dart` mediante
`SUelosAR_MAPLIBRE_NATIVE`. El valor por defecto del código es `false`; los
entrypoints Android `prodRelease` agregan explícitamente
`--dart-define=SUelosAR_MAPLIBRE_NATIVE=true`. No se debe concluir que todas
las variantes usen MapLibre solo por compartir el mismo código.

## Responsabilidades

### Flutter y `GisMapScreen`

`lib/gis/gis_map_screen.dart` conserva la pantalla, estado de herramientas,
navegación, búsqueda, selección de provincia, integración con repositorios,
GPS, favoritos, marcadores y flujo de detalles del polígono. La lógica de
negocio y la persistencia no pasan a MapLibre.

`lib/gis/engine/soil_map_engine.dart` define el contrato independiente del
engine: superficie del mapa, cámara, proyección geográfica/pantalla,
visibilidad de capas, selección, referencias, marcadores, ubicación y geometría
de mediciones. `FlutterMapEngine` implementa el contrato usando FlutterMap y
los widgets que entrega la pantalla.

### MapLibre Native

`lib/gis/engine/maplibre_engine.dart` implementa el mapa nativo y sus capas de
polígonos, bordes y selección. El engine recibe rutas locales de PMTiles desde
`GisNativeMapSourceProvider`, enlaza un servidor HTTP en loopback y entrega a
MapLibre los bytes MVT que devuelve `PmTilesArchive.tile()`. En Android, la
configuración de red limita el tráfico HTTP permitido a `127.0.0.1`; no es un
servicio de mapas remoto.

La pantalla Flutter sigue manteniendo el repositorio de features decodificados
para búsqueda, detalles y compatibilidad con el fallback. La ruta nativa de
renderizado y la ruta Dart de datos coexisten; no se debe asumir que activar
MapLibre elimina toda lectura o decodificación Dart.

Las capas de referencia se preparan desde los GeoJSON locales
`assets/maps/agronomic_reference_map*.json` mediante
`lib/gis/engine/maplibre_reference_basemap.dart`. Las clases de
`maplibre_geographic_annotations.dart`, `maplibre_measurement_data.dart`,
`maplibre_measurement_styles.dart`, `maplibre_province_highlight_data.dart` y
`lib/gis/measurement_*.dart` convierten y sincronizan localidades, etiquetas
administrativas, límites, marcadores, ubicación, resaltado provincial y
geometrías de medición con las fuentes/capas nativas. Los controles Flutter y
los objetivos de interacción que la pantalla conserva siguen siendo overlays.

El engine instala y actualiza fuentes/capas después de cargar el estilo; las
actualizaciones que requieren orden pasan por colas serializadas. Los eventos
de cámara notifican a `GisMapScreen` para sincronizar controles y overlays. La
selección usa `featuresAtPoint` sobre las capas visibles, construye el
`GisFeature` seleccionado y conserva el identificador de cobertura en el ID
cuando corresponde. La resolución de nombres de series continúa en las capas
de datos Flutter.

## Variantes de renderer

| Variante/entrada | Renderer seleccionado por la configuración actual |
| --- | --- |
| Android `prodRelease` y AAB de Google Play | MapLibre Native, con el define explícito |
| Android `beta` mediante `scripts/build_android_release.ps1` | FlutterMap fallback; ese script no añade el define de MapLibre |
| Android `web` standalone | Depende del define; el flavor empaqueta los PMTiles como assets regulares y no solicita módulos Play bajo demanda |
| Windows `build_windows.bat` | MapLibre Native; el batch pasa `SUelosAR_MAPLIBRE_NATIVE=true` y conserva el archivo local de defines |
| Configuración VS Code de depuración MapLibre | MapLibre si pasa `SUelosAR_MAPLIBRE_NATIVE=true` |

La documentación de esta matriz describe los comandos presentes en el árbol
verificado; no afirma equivalencia visual ni de rendimiento entre variantes.

## Datos provinciales y operación offline

Las fuentes PMTiles se mantienen por cobertura en
`lib/gis/map_coverage.dart`, `lib/gis/province_config.dart` y
`lib/gis/multi_coverage_repository.dart`. El repositorio de cada cobertura
mantiene lectura aleatoria PMTiles, MVT, caché y features con atributos.
Los datos de referencia asociados están en assets GeoJSON locales.

En Android `prod` y `beta`, Play Feature Delivery instala los módulos
`buenosAiresPmtiles`, `santaFePmtiles` y `cordobaPmtiles` cuando el usuario los
solicita. `PmtilesDeliveryChannel` serializa las instalaciones de módulos
distintos y comparte la petición concurrente del mismo módulo. Por eso no se
debe documentar ni implementar como si las tres descargas se ejecutaran en
paralelo. Al completar una instalación se actualiza el acceso a assets y los
PMTiles quedan disponibles localmente para consulta offline.

El flavor Android `web` es el APK standalone para distribución directa; no es
Flutter Web. En ese flavor se incluyen los mapas como assets normales y se
desactiva la entrega bajo demanda.

## Plataformas y límites conocidos

- La selección MapLibre de producción está configurada explícitamente en
  Android `prodRelease`.
- El build Release Windows selecciona MapLibre mediante `build_windows.bat`.
  Esto valida la selección de renderer y la compilación nativa, pero no
  demuestra por sí solo paridad visual ni funcional en ejecución.
- `integration_test/maplibre_reference_visibility_profile_test.dart` cubre
  etiquetas y visibilidad por zoom. El registro previo en `AGENTS.md` reportó
  que las etiquetas de localidades no aparecían. Sigue pendiente validar su
  renderizado visual actual en Windows y Android; no afirmar que ese hallazgo
  está resuelto hasta inspeccionar la aplicación en ejecución.
- El tag y la promoción a `main` identifican el release de código 1.8.0; no
  prueban por sí solos que el AAB haya sido publicado en Play.

## Componentes principales

- `lib/gis/gis_map_screen.dart`
- `lib/gis/engine/soil_map_engine.dart`
- `lib/gis/engine/maplibre_engine.dart`
- `lib/gis/engine/flutter_map_engine.dart`
- `lib/gis/engine/maplibre_reference_basemap.dart`
- `lib/gis/engine/maplibre_geographic_annotations.dart`
- `lib/gis/gis_repository.dart`
- `lib/gis/multi_coverage_repository.dart`
- `lib/gis/native_map_source.dart`
- `lib/gis/pmtiles_delivery_channel.dart`
- `android/buenosAiresPmtiles/`, `android/santaFePmtiles/` y
  `android/cordobaPmtiles/`
