# Santa Fe

**Estado:** VERIFIED (con puntos PENDING)
**Última verificación:** 2026-12-21

| Tema | Dato |
|---|---|
| Integración | Registrada. |
| Fuente | La app declara "INTA (GeoJSON)". |
| Licencia, escala, CRS de origen | PENDING. |
| Archivo | `assets/maps/santa_fe_soil_polygons.pmtiles`, capa `soil_polygons`. |
| Mapa de referencia | `assets/maps/agronomic_reference_map_santa_fe.json` (IGN WFS y GeoRef, según comentario de `province_config.dart`). |
| Identificadores de serie | Código inicial del valor `SERIE*`, sin fase; comparación sin distinguir mayúsculas. |
| Índice | `assets/data/santa_fe_series_index.json`, 213 series, `pageOffset` 12. |
| PDF | `assets/pdfs_santa_fe/mapa_suelos_santa_fe.pdf`, consolidado. |
| Offline | AAB `prod`: módulo bajo demanda; APK `prodRelease`: dentro del APK. Índice y PDF en la app base. |
| Tests | `test/santa_fe_*_test.dart`, `integration_test/santa_fe_pdf_viewer_test.dart`. |

## Campos y lógica `comp*`

- El PMTiles declara `SERIE1–6` y `PORC1–6`; no tiene `FASE*` ni `comp*`.
- `dominantSeriesCode` y `resolveDominantSeries` (`santa_fe_series_repository.dart`) leen
  `comp1..6` y `comp*_porc`. **Ningún código de `lib/` llama a `resolveDominantSeries`**, y
  `dominantSeriesCode` solo lo usan ese método y `test/santa_fe_series_repository_test.dart`.
  El historial de la rama (`git log -S`) solo registra su alta en `407fafe`, sin llamadas en `lib/`.
- Sí se usa `extractSeriesCode`, que comparte la extracción del código.
- *Inferencia:* es lógica del GeoJSON previo a los PMTiles. No se eliminó.
- El índice declara `pageOffset` 12; no se encontró código de `lib/` que lo lea.

## Limitaciones

El código documenta componentes del GeoJSON sin serie correspondiente en el PDF (clases
misceláneas o series de provincias vecinas): en esos casos no hay ficha PDF.
Ver `lib/repositories/santa_fe_series_repository.dart`.
