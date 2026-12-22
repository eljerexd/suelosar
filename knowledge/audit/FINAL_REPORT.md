# Informe final del sistema de conocimiento

**Estado:** VERIFIED (resultados de comandos ejecutados el 21/12/2026)
**Última verificación:** 2026-12-21

> **Actualización posterior:** la numeración (C-01) se decidió el 21/12 ([DEC-009](../decisions/DECISIONS.md)).
> Las menciones de abajo describen el estado anterior. La validación funcional desde una sesión
> nueva de Claude Code sigue pendiente ([prueba de aceptación](../procedures/acceptance_test.md)). El usuario
> no usa Codex: no forma parte de los criterios de aceptación.

## 1. Estado inicial

- Rama `beta`, HEAD `a6f0b0a4c96e1e48d2f417ff8a9c5239d57d1163`.
- Antes de empezar había 19 archivos modificados (mapa de referencia de San Luis, `docker/`,
  tests de integración, motor MapLibre, `pubspec.yaml`, herramientas) y sin rastrear
  `docs/INVENTARIO_FUNCIONAMIENTO_SUELOSAR.md` y `docs/suelosar_knowledge_guides/`.
- Se guardaron hashes SHA-256 de esos archivos y de `AGENTS.md`/`CLAUDE.md`.

### Cambios concurrentes durante el trabajo

A las 17:46 se modificaron o crearon, **desde fuera de esta sesión**, archivos de la integración
de series de San Luis: `pubspec.yaml` (dos assets), `lib/constants/asset_paths.dart`,
`lib/gis/` (pantalla, resolvedores, configuración y tres archivos nuevos), `lib/models/soil_card.dart`,
dos pantallas, dos tests y dos JSON en `assets/data/`. No se tocaron ni revirtieron.
Quedan registrados en [la ficha de San Luis](../gis/provinces/san_luis.md).

Los demás archivos que ya estaban modificados conservan su hash inicial (salvo `pubspec.yaml`,
que ya tenía `+36` y recibió esas dos líneas de assets).

## 2. Inventario

54 documentos preexistentes catalogados (más 23 páginas nuevas, 77 en total) se distribuyen así: instrucciones y raíz,
`docker/`, `docs/` (incluidos los informes fechados de Windows) y `supabase/`. El detalle está en
[DOCUMENT_INVENTORY.md](DOCUMENT_INVENTORY.md); las cifras exactas, en `knowledge status`.

**Cubierto:** arquitectura, módulos, GIS, cuatro provincias, Android, Windows, web, sync,
analítica, procedimientos, decisiones, problemas.
**Incompleto:** licencias cartográficas, pipelines de datos no reproducibles, mediciones y
exportación, procedimiento único de release, lectura completa de informes históricos, sitio web externo.

## 3. Archivos

**Creados:** todo `knowledge/` (páginas, `catalog.yaml`, `tools/knowledge.ps1`,
`tools/knowledge.cmd`, `tools/test-knowledge.ps1`).
**Modificados:** `AGENTS.md` y `CLAUDE.md`, solo con un bloque agregado al final; el contenido
anterior quedó byte a byte como prefijo.

Nota: las guías prohíben modificar archivos ignorados por Git y a la vez piden integrar
`AGENTS.md` y `CLAUDE.md`, que lo están. Se siguió la instrucción específica, solo por anexado.
Por estar ignorados, ese bloque no viaja con el repositorio.

## 4. Cómo se consulta

- Claude Code carga `CLAUDE.md`, que remite a `AGENTS.md` y `knowledge/INDEX.md`.
- Cualquiera: `.\knowledge\tools\knowledge.cmd search|index|status|validate`.

## 5. Pruebas ejecutadas

| Prueba | Resultado |
|---|---|
| `flutter analyze --no-pub` | Código 0, sin observaciones; repetido tras los cambios concurrentes, igual. |
| `flutter test --no-pub` | Código 0: 754 aprobados, 3 omitidos (requieren un harness HTTP local). Ejecutado 17:41–17:44, **antes** de los cambios concurrentes: no los cubre. |
| `test-knowledge.ps1` | 13 casos, 0 fallas. |
| `knowledge validate` (E) | Ver sección 6. |

### Consultas de prueba

Las respuestas salen de la búsqueda y de los documentos enlazados.

- **A. Arquitectura y módulos** — `search gis motor modulos` → [MODULE_MAP.md](MODULE_MAP.md):
  app, GIS (pantalla, motores, datos), entrega, series, mediciones, sync, actualizador, pipeline.
- **B. Santa Fe frente a Buenos Aires** — `search series Santa Fe` → [data_models.md](../gis/data_models.md):
  Santa Fe resuelve un código con fase contra un índice y un rango de páginas de un PDF único;
  Buenos Aires resuelve un nombre contra un PDF por serie. No son equivalentes.
- **C. PMTiles de Buenos Aires** — `search PMTiles Android Windows` → [pmtiles.md](../gis/pmtiles.md):
  (corregido el 21/12: módulo bajo demanda solo en el AAB; los APK, incluido `prodRelease`, lo llevan dentro); Windows, copiado por
  CMake a `data/buenos_aires_pmtiles`. Pendiente: probar la entrega.
- **D. Mapa y release** — `search autorizaciones mapa release` →
  [before_changes.md](../procedures/before_changes.md). Las reglas se localizan, pero **sí se
  contradicen** en la numeración de builds (C-01).

**Límite de estas pruebas:** las hizo el mismo agente que escribió la base, en la misma sesión.
No son una prueba independiente.
Claude Code en una sesión nueva: pendiente.

## 6. Validador

Resultado sobre el repositorio real: código 0, 0 errores y 1 advertencia (`README.md` y
`PROJECT.md` comparten el título "SuelosAR"; es esperable).

## 7. Contradicciones y referencias rotas

13 registradas en [OPEN_QUESTIONS.md](OPEN_QUESTIONS.md). Las que importan:

1. Numeración de builds: instrucciones incompatibles (C-01).
2. El PMTiles de Buenos Aires está ignorado por Git, pero sus metadatos ampliados están commiteados (KI-05).
3. `README.md`, `PROJECT.md` y el inventario no incluyen San Luis (C-04).

No se encontraron enlaces Markdown rotos en los documentos catalogados. Sí hay referencias de
texto a archivos ausentes en esta rama (`data/provinces/**`, informes citados en comentarios).

## 8. Criterios de aceptación

- [x] Inventario generado.
- [x] Índice central navegable.
- [x] Catálogo sin IDs duplicados.
- [x] Documentos relevantes enlazados (los informes fechados, vía catálogo e inventario).
- [x] Estados trazables.
- [x] Instrucciones compartidas integradas.
- [x] Búsqueda local funcional.
- [x] Validador ejecutado.
- [x] Consultas sobre documentos reales (con el límite indicado).
- [x] Contradicciones y faltantes registrados.
- [x] Mantenimiento documentado ([README.md](../README.md)).
- [x] Sin cambios de código ni distribución por parte de esta tarea.
- [x] Sin build de producto, instalación, publicación, commit ni push.

`flutter test` compila código de prueba en cachés locales; no genera binarios de la aplicación
ni consume número de build.

## 9. Pendientes

- Decidir la regla de numeración (C-01).
- Respaldar o versionar el PMTiles de Buenos Aires.
- Probar la integración en una sesión nueva de Claude Code.
- Decidir si `knowledge/` se commitea.
- Actualizar `README.md` y `PROJECT.md` (no se editaron).
