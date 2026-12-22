# Modelos de datos por provincia

**Estado:** VERIFIED (código e índices en `assets/data/`)
**Última verificación:** 2026-12-21
**Ámbito:** unión polígono → unidad → serie → PDF

**No asumir que un modelo provincial sirve para otra provincia.**

> La columna de San Luis describe el **árbol de trabajo**, con cambios sin commitear y en curso;
> ver [la ficha de San Luis](provinces/san_luis.md).

| | Buenos Aires | Santa Fe | Córdoba | San Luis |
|---|---|---|---|---|
| Campos en el PMTiles | `SERIE1–6`, `PORC1–6` | `SERIE1–6`, `PORC1–6` | `SERIE1–8`, `PORC1–5` | `SERIE1–6`, `PORC1–6`, vacíos en lo revisado |
| Valores `SERIE*` | Nombres de serie | Códigos con fase (`"CER cc"`) | Nombres completos | La composición sale de un JSON aparte |
| Resolución a nombre | Identidad | Código → nombre por índice | Identidad | Identidad (nombre ya en el JSON) |
| PDF | Un archivo por serie | Un PDF consolidado, rango de páginas por **código** | Un PDF consolidado, rango de páginas por **nombre** | Un PDF consolidado de 70 fichas por serie, estado `review` |
| Carpeta | `assets/pdfs/` | `assets/pdfs_santa_fe/` | `assets/pdfs_cordoba/` | `assets/pdfs_san_luis/` |
| Índice | `assets/data/soil_maps.json` (403 entradas) y nombres de archivo | `santa_fe_series_index.json` (213 series) | `cordoba_series_index.json` (409 series, 833 páginas) | `san_luis_series_catalog.json` (70 series, 144 páginas) |
| Resolver | `BuenosAiresSeriesResolver` | `SantaFeSeriesResolver` | `CordobaSeriesResolver` | `SanLuisSeriesResolver` (por ID de serie) |
| Metadatos extra | `buenos_aires_feature_metadata.json` (2.815 entradas, clave `[OBJECTID, SIMBC]`) | — | `cordoba_feature_metadata.json` (1.423, clave `OBJECTID`, verifica `SIMBC`) y suplemento de porcentajes (3 unidades) | — |

Código: `lib/gis/series_resolver.dart`, `lib/repositories/`,
`lib/gis/buenos_aires_feature_metadata_repository.dart`,
`lib/gis/cordoba_feature_metadata_repository.dart`,
`lib/gis/cordoba_series_percentage_repository.dart`.

## Cuántas series lee el código

`GisSoilSeries.fromProperties` (`lib/gis/gis_soil_series.dart`) recorre `SERIE1`–`SERIE8` con
`PORC*` y `FASE*`, para todas las provincias. Los comentarios que dicen `SERIE1..6` son anteriores.
Que el código admita ocho **no** significa que cada provincia los tenga: la tabla indica los campos
declarados en los metadatos de cada PMTiles (21/12). Ningún PMTiles declara `FASE*`.

## Reglas observadas

- Los metadatos solo completan propiedades vacías del polígono; no sobrescriben la fuente.
- Si un nombre de Buenos Aires coincide con más de un PDF, la interfaz pide elegir
  (`alternativeAssetPaths`).
- Un código o nombre sin entrada en el índice no abre PDF; no se inventa equivalencia.
- Cartografía (PMTiles), metadatos auxiliares (JSON) y documentos (PDF) son tres cosas distintas.
- `assets/data/soil_metadata.json` se empaqueta, pero ninguna pantalla usa `SoilMetadataService`.

## Fichas provinciales

[Buenos Aires](provinces/buenos_aires.md) · [Santa Fe](provinces/santa_fe.md) ·
[Córdoba](provinces/cordoba.md) · [San Luis](provinces/san_luis.md)
