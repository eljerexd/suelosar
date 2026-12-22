# San Luis

**Estado:** PENDING (integración en curso, sin commitear y sin validación en ejecución)
**Última verificación:** 2026-12-21
**Ámbito:** árbol de trabajo sobre `a6f0b0a`

| Tema | Dato |
|---|---|
| Fuente | INTA y Gobierno de la Provincia de San Luis. |
| Licencia | **PENDING:** el código advierte que la respuesta informal de contacto no es autorización institucional definitiva sobre todos los documentos e imágenes. |
| Archivo | `assets/maps/san_luis_soil_polygons.pmtiles`, capa `soil_polygons`. |
| Clave estable | `hoja\|ogc_fid` (comentario de `asset_paths.dart`). |
| Atributos de serie en el PMTiles | `SERIE1–6` y `PORC1–6` declarados; vacíos en las estadísticas revisadas. |
| Distribución | Módulo bajo demanda `sanLuisPmtiles` en el AAB (los APK lo llevan dentro, como las demás); Windows, `data/san_luis_pmtiles/`. |
| Mapa de referencia | `tool/build_san_luis_reference_map.dart` (IGN WFS y GeoRef). |
| Selección | Validada contra la geometría (`validatesHitGeometry`). |
| Tests | `test/san_luis_*_test.dart`, `test/map_coverage_san_luis_test.dart`. |

## Qué existe en el árbol (21/12)

| Pieza | Situación |
|---|---|
| Cartas de hoja | Retiradas de la aplicación el 21/12: solo se distribuyen las fichas por serie. El PDF sigue en `HEAD`. |
| Composición por unidad | `san_luis_unit_composition.json`, clave `HOJA` + `SIMBC`: 274 confirmadas, 20 parciales, 1 discrepante, 84 sin series, 118 agua o misceláneas. Sin commitear. |
| Catálogo de series | `san_luis_series_catalog.json`, 70 series, 144 páginas, `pdfStatus: "review"`. Sin commitear. |
| PDF por series | `san_luis_series.pdf`, 70 fichas, 144 páginas, unos 2,3 MB (fuentes compactadas). Sin commitear. |
| Código | `san_luis_unit_composition_repository.dart`, `san_luis_series_repository.dart`, `san_luis_unit_details.dart`, `SanLuisSeriesResolver`. |
| Empaquetado | `pubspec.yaml` incluye los dos JSON y toda la carpeta `assets/pdfs_san_luis/`. |

`SanLuisSeriesResolver` ofrece la ficha si la serie está en el catálogo y el PDF está en el paquete;
no consulta `pdfStatus` para decidirlo.

## Qué NO está establecido

- Que la integración esté terminada: el PDF existe, pero el catálogo lo marca en revisión y los
  archivos seguían cambiando.
- Que todo el contenido sea correcto: el 21/12 se comprobaron páginas, nombres y vínculos de las 70 fichas y los
  399 vínculos serie-unidad; no se releyó cada cifra contra los libros.
- Composición completa: hay 20 unidades parciales (el libro no imprime porcentaje) y 1 discrepante (San Luis, Mo).
- Funcionamiento en Android o Windows: no se ejecutó.

## Pendientes

- Terminar y commitear el trabajo; después revisar esta ficha, `data_models.md`, DEC-008 y KI-09.
- El código cita un "informe 10, sección 15" y un "plan 06" que no están en el repositorio.
