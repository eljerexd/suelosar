# Mapa de módulos

**Estado:** VERIFIED (rutas e imports principales; no es una auditoría línea por línea)
**Última verificación:** 2026-12-21

| Módulo | Responsabilidad | Rutas principales | Dependencias | Tests | Documentación |
|---|---|---|---|---|---|
| Arranque y app | Inicialización, rutas, tema | `lib/main.dart`, `lib/app/` | sync, servicios, analítica | `test/widget_test.dart`, `test/app_rebuild_performance_test.dart` | `docs/INVENTARIO_FUNCIONAMIENTO_SUELOSAR.md` |
| GIS: pantalla | Mapa y herramientas | `lib/gis/gis_map_screen.dart`, `lib/gis/widgets/` | motor, repositorios, modelos | `test/search_overlay_performance_test.dart`, `integration_test/` | [gis/overview.md](../gis/overview.md) |
| GIS: motores | Render y selección | `lib/gis/engine/` | maplibre, flutter_map | `test/maplibre_*_test.dart`, `test/gis_renderer_selection_test.dart` | [gis/overview.md](../gis/overview.md) |
| GIS: datos | PMTiles, MVT, coberturas | `lib/gis/gis_repository.dart`, `multi_coverage_repository.dart`, `map_coverage.dart` | pmtiles, vector_tile | `test/multi_coverage_*_test.dart`, `test/gis_repository_lifecycle_test.dart` | [gis/pmtiles.md](../gis/pmtiles.md) |
| Entrega de mapas | Módulos on-demand | `lib/gis/*pmtiles_delivery*.dart`, `android/*Pmtiles/`, `PmtilesDeliveryBridge.kt` | Play Feature Delivery | `test/*pmtiles_delivery*_test.dart` | [platforms/android.md](../platforms/android.md) |
| Series y cartas | Serie → PDF, catálogo, visor | `lib/repositories/`, `lib/screens/soil_maps_screen.dart`, `pdf_viewer_screen.dart` | pdfrx, `assets/data/` | `test/*series*_test.dart`, `test/pdf_viewer_screen_test.dart` | [gis/data_models.md](../gis/data_models.md) |
| Mediciones y exportación | Distancia, área, CSV/GeoJSON/PDF | `lib/export/`, `lib/gis/measurement_*.dart`, `lib/screens/measurements_screen.dart` | share_plus, syncfusion_flutter_pdf | `test/measurement_*_test.dart` | — (vacío documental) |
| Datos del usuario | Favoritos, marcadores, preferencias | `lib/models/`, `lib/services/*favorites*`, `settings_service.dart` | shared_preferences | `test/favorite_system_separation_test.dart` | [integrations/sync.md](../integrations/sync.md) |
| Sincronización | Cola, merge, vinculación | `lib/sync/`, `lib/pairing/`, `supabase/` | supabase_flutter | `test/sync_*_test.dart`, `test/device_pairing_service_test.dart` | [integrations/sync.md](../integrations/sync.md) |
| Actualizador Windows | Releases, diferencial, instalación | `lib/services/windows_*`, `tool/build_windows_*`, `SetupSuelosAR.iss` | GitHub Releases, rhttp, archive | `test/services/`, `test/widgets/windows_*` | [platforms/windows.md](../platforms/windows.md) |
| Analítica | Eventos y telemetría | `lib/analytics/` | Firebase, endpoint propio | `test/analytics_verification_test.dart`, `test/windows_install_analytics_service_test.dart` | [integrations/analytics.md](../integrations/analytics.md) |
| Pipeline cartográfico | Shapefile → PMTiles | `docker/`, `tool/optimize_buenos_aires_pmtiles.dart`, `tool/build_san_luis_reference_map.dart` | GDAL, Tippecanoe | `docker/validate_map.py` | `docker/README.md` |

Dependencias internas entre módulos no listadas aquí: `PENDING`.
