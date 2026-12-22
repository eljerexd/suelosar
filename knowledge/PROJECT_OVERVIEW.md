# SuelosAR: visión general

**Estado:** VERIFIED (lectura de código y configuración)
**Última verificación:** 2026-12-21
**Ámbito:** rama `beta`, HEAD `a6f0b0a`, árbol con cambios sin commitear

## Propósito

Aplicación Flutter para consultar las Cartas de Suelo del INTA (Argentina), pensada para
funcionar sin conexión. Fuentes: `../PROJECT.md`, `../README.md`.

## Plataformas

| Plataforma | Situación |
|---|---|
| Android | Distribución por flavors, módulos bajo demanda para tres provincias en el AAB; el APK incluye los mapas. |
| Windows | Instalador Inno Setup con actualizador propio. |
| iOS, macOS, Linux, web | Hay carpetas Flutter; no hay distribución documentada. |

## Capacidades presentes en el código

- Mapa de polígonos de suelo: Buenos Aires, Santa Fe, Córdoba y San Luis (`lib/gis/map_coverage.dart`).
- Mapa de referencia offline por provincia (`assets/maps/`).
- Búsqueda, ficha de unidad, favoritos, marcadores, mediciones, análisis de lote (`lib/gis/gis_map_screen.dart`).
- Biblioteca de cartas en PDF (`lib/screens/soil_maps_screen.dart`).
- Exportación de mediciones (`lib/export/`).
- Sincronización opcional entre dispositivos (`lib/sync/`, `lib/pairing/`).
- Actualizador de Windows (`lib/services/`).

Que el código exista no significa que esté validado en ejecución: ver
[problemas conocidos](known_issues/KNOWN_ISSUES.md).

## Tecnologías (`pubspec.yaml`)

Flutter/Dart (`sdk ^3.13.0`), `maplibre` y `maplibre_native` 0.4.0-pre.1, `flutter_map` ^8.3.1,
`pmtiles` 2.0.0, `vector_tile` 4.0.0, `supabase_flutter` 2.16.0, `shared_preferences`,
`pdfrx`, Firebase (analítica y Crashlytics), Play Feature Delivery, Inno Setup.

Versión en el árbol de trabajo: `1.8.1+36` (**sin commitear**; HEAD tiene `1.8.1+35`).

## Mapa de módulos

Ver [audit/MODULE_MAP.md](audit/MODULE_MAP.md).

## Pendiente

- Licencias y atribución definitiva de las fuentes cartográficas.
- Qué versión está publicada hoy en cada canal (no se consultó ningún servicio externo).
