# Contradicciones, duplicaciones y vacíos

**Estado:** VERIFIED (cada fila se comparó con los archivos citados)
**Última verificación:** 2026-12-21

## Situación de las contradicciones

Categorías: **Cerrada** (la evidencia la resuelve y no queda texto que induzca a error en una
decisión), **Texto pendiente** (el hecho está establecido; falta corregir un archivo fuera de
`knowledge/`) y **Decisión pendiente** (la evidencia no alcanza; decide el usuario).

| ID | Prioridad | Contradicción | Hecho establecido | Situación |
|---|---|---|---|---|
| C-05 | Alta | `CLAUDE.md`: migración por etapas no iniciada | MapLibre está en producción | **Cerrada** ([DEC-012](../decisions/DECISIONS.md)). |
| C-14 | Alta | `AGENTS.md`: flutter_map es el motor de producción / MapLibre lo es en `prodRelease` | Depende del define de compilación, no de la plataforma ([tabla](../gis/overview.md)) | **Cerrada:** `AGENTS.md` marca el plan anterior como histórico. |
| C-02 | Media | Notas del 18/11: canónico `main`, `f7f6d7c`, `1.8.2+27` | Hoy se trabaja en `beta` (`a6f0b0a`), un commit por delante de `main` | **Cerrada** en `CLAUDE.md` (marcada como histórica); quedan notas fechadas en `AGENTS.md`. |
| C-04 | Media | `README.md`, `PROJECT.md`, inventario: tres provincias | `map_coverage.dart`: cuatro | **Texto pendiente**; esperar a que cierre San Luis. |
| C-09 | Media | `asset_paths.dart`: siete hojas; índice PDF: seis | Ambos son correctos: el PMTiles tiene siete valores de `HOJA`; la hoja **«San Luis» no tiene carta PDF** en el índice | **Cerrada.** |
| C-12 | Media | `AGENTS.md`: no lanzar Windows / lanzar la app si cambió UI o GIS | Ambas reglas están en el archivo | **Decisión pendiente** para cambios solo de UI. |
| C-03 | Baja | `README.md`: `1.8.1+33` | `pubspec.yaml`: `1.8.1+36` sin commitear (HEAD `+35`) | **Texto pendiente** en `README.md`. |
| C-06 | Baja | `PROJECT.md`: GPS, mapa base y buscador como objetivos futuros | Implementados en `lib/gis/` | **Texto pendiente** en `PROJECT.md`. |
| C-07 | Baja | Auditoría 08/11: Windows no pasa el define | `build_windows.bat` lo pasa y la compilación local del 18/12 contiene MapLibre | **Cerrada** (la auditoría es histórica). |
| C-08 | Baja | Comentario: Córdoba 734 páginas | El índice declara 833 | **Texto pendiente** (comentario en código). |
| C-10 | Baja | Tamaño de Buenos Aires 164.012.142 frente a 164.000.486 | El valor fijo se muestra en la interfaz | **Texto pendiente** (dos archivos de código). |
| C-11 | Baja | Inventario 15/12: ampliación de Buenos Aires no incorporada | Incorporada en `a6f0b0a` | **Cerrada** (documento fechado). |
| C-13 | Baja | Fase 1 de sync: tabla `settings` | `SyncEngine` descarta las operaciones `settings` como heredadas (`sync_engine.dart`) | **Cerrada.** |

| C-15 | Media | Flavor `beta`: el script compilaba sin el define | El script lo agrega y Gradle lo exige | **Cerrada** ([DEC-013](../decisions/DECISIONS.md)). |

**C-01** (numeración) quedó decidida antes: [DEC-009](../decisions/DECISIONS.md). El inventario del
15/12 conserva el texto anterior como registro fechado.

## Duplicaciones

- ~30 informes `WINDOWS_*` sobre el mismo actualizador: es historial de QA, no procedimiento vigente.
- Tres "readiness" de 1.8.1 (16–17/11) con dictámenes solapados.
- Reglas repetidas y divergentes entre `AGENTS.md`, `CLAUDE.md` y `PROJECT.md`.
- `ARQUITECTURA_GIS_MAPLIBRE_1_8_ES.md`, el inventario y [gis/overview.md](../gis/overview.md) cubren el motor; la última es la síntesis.

## Referencias a archivos ausentes en esta rama

- `data/provinces/**` (citados en la auditoría del 08/11).
- "informe 10", "plan 06" (comentarios de San Luis) y `PLAN_INTEGRACION_BA_BETA.md` (inventario).
- Evidencias y candidatos en discos locales fuera del repositorio (notas de `AGENTS.md`/`CLAUDE.md`).

## Vacíos

- Licencias y procedencia de cada fuente cartográfica.
- Pipeline reproducible para Santa Fe, Córdoba, San Luis y la ampliación de Buenos Aires.
- Procedimiento de respaldo del PMTiles de Buenos Aires.
- Registro de versiones publicadas por canal y del renderer con que se compiló cada una.
- Las reglas de commit y push figuran en `CLAUDE.md` pero no en `AGENTS.md`.
- `AGENTS.md` menciona `maplibre_gl`; las dependencias actuales son `maplibre` y `maplibre_native` `0.4.0-pre.1`.
- `VERIFIED` abarca documentos que mezclan comprobaciones propias con texto de otras fuentes.
- Documentación de mediciones y exportación.
- Procedimiento vigente y único de release (hoy disperso).
- Contenido de los informes históricos: se leyeron sus encabezados y veredictos, no completos.
