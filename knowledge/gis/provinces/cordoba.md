# Córdoba

**Estado:** VERIFIED (con puntos PENDING)
**Última verificación:** 2026-12-21

| Tema | Dato |
|---|---|
| Integración | Registrada. |
| Escalas declaradas | 1:50.000 y 1:100.000; cobertura residual 1:500.000 (`province_config.dart`). |
| Fuente y licencia | PENDING. Un comentario menciona atributos WFS. |
| Archivo | `assets/maps/cordoba_soil_polygons.pmtiles`, capa `soil_polygons`. |
| Etiquetas | No dibuja el símbolo de unidad sobre el mapa (`showPolygonUnitSymbols: false`). |
| Identificadores | `OBJECTID`; series por nombre normalizado (mayúsculas, acentos, separadores). |
| Campos de serie | `SERIE1–8` y `PORC1–5` (metadatos del PMTiles); es la única provincia con `SERIE7` y `SERIE8`. |
| Metadatos | `cordoba_feature_metadata.json` (1.423 entradas: clase, subclase, IP, fases); se descartan si `SIMBC` no coincide. |
| Porcentajes | Suplemento curado solo para `SEl3`, `BYc3` y `Ota5`. |
| PDF | `assets/pdfs_cordoba/cordoba_series.pdf`; índice de 409 series y 833 páginas. |
| Offline | AAB `prod`: módulo bajo demanda; APK `prodRelease`: dentro del APK. |
| Tests | `test/cordoba_*_test.dart`. |

## Observaciones

- El comentario de `lib/repositories/cordoba_series_repository.dart` dice 734 páginas; el índice
  declara 833. Manda el índice; el comentario está desactualizado.
- "Suelos menores" o "roca expuesta" no son series y no tienen PDF.
- Los informes de `data/provinces/cordoba/` citados por la auditoría del 08/11 no están en esta rama.

## Paisaje en la ficha GIS (2026-12-22)

- El PMTiles solo trae `PAISAJE` en 52 de 1.959 unidades.
- `assets/data/cordoba_unit_landscapes.json` (clave `OBJECTID`, verificada con `SIMBC`) completa 1.162 más
  con la descripción de la unidad cartográfica de las cartas 1:50.000 de `suelos.cba.gov.ar`: 1008 de la
  hoja donde está la unidad y 154 de la hoja más cercana que describe ese símbolo.
- Sin paisaje: 745 = 545 polígonos sin símbolo (por ubicación, en su mayoría pueblos, ríos y lagunas) + 200 con símbolo sin descripción hallada.
- Cartas descargadas: `Desktop\DESARROLLO SUELOSAR\Cordoba\cartas_sitio` (fuera del repositorio).
- El texto es un resumen: las primeras oraciones de la carta, hasta unos 350 caracteres, sin reescribir.
- Lo aplica `CordobaFeatureMetadataRepository` al abrir la ficha; el mapa no cambia.
