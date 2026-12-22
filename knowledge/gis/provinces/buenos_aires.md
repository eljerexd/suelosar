# Buenos Aires

**Estado:** VERIFIED (con puntos PENDING)
**Última verificación:** 2026-12-21

| Tema | Dato |
|---|---|
| Integración | Registrada; cobertura predeterminada. |
| Fuente | Shapefile `Suelos_BA_50mil_V2` en `docker/input/` (ignorado por Git). |
| Escala | La app muestra 1:50.000. **PENDING:** el inventario del 15/12 indica que el XML fuente no declara escala. |
| Licencia | PENDING. |
| Archivo | `assets/maps/soil_polygons.pmtiles` (ignorado por Git), capa `soil_polygons`. |
| CRS de origen | PENDING. |
| Límites | Latitud −41,054502 a −33,270843; longitud −63,457031 a −56,656494 (`map_coverage.dart`), incluye Villarino y Patagones. |
| Atributos usados | `SIMBC`, `CAP_USO`, `Nombre_UC`, `SERIE1–6`, `PORC1–6`, `OBJECTID`. El PMTiles declara series solo hasta `SERIE6`. |
| Metadatos | `assets/data/buenos_aires_feature_metadata.json`, 2.815 entradas, clave `[OBJECTID, SIMBC]` (los `OBJECTID` no son únicos). |
| PDFs | Un archivo por serie en `assets/pdfs/`; catálogo `assets/data/soil_maps.json`. |
| Offline | AAB `prod`: módulo bajo demanda; APK `prodRelease`: dentro del APK. PDFs y metadatos en la app base. |
| Tests | `test/buenos_aires_*_test.dart`, `test/pdf_series_name_resolution_test.dart`, `test/series_pdf_ambiguity_test.dart`. |

## Particularidades y riesgos

- La ampliación con Villarino y Patagones quedó commiteada en `a6f0b0a` (metadatos y límites),
  pero el PMTiles solo existe localmente: no se puede reconstruir desde Git.
- El inventario del 15/12 describe esa ampliación como no incorporada: es histórico.
- `docker/PERFORMANCE.md` mide 2.274 polígonos: corresponde a la capa anterior.
- **PENDING:** conteo real de polígonos del PMTiles actual y origen/escala de los agregados.
