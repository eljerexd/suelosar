# Índice de conocimiento de SuelosAR

Punto de entrada. Abrí solo lo que corresponda a la tarea. El estado de cada documento está en
`catalog.yaml`; **los documentos fechados de `docs/` son mayormente históricos**.

## Visión general
- [PROJECT_OVERVIEW.md](PROJECT_OVERVIEW.md) — qué es, plataformas, capacidades y tecnologías.
- [../README.md](../README.md) — presentación y comandos (versión citada desactualizada).
- [../PROJECT.md](../PROJECT.md) — visión y reglas de desarrollo (no menciona San Luis).

## Arquitectura y módulos
- [audit/MODULE_MAP.md](audit/MODULE_MAP.md) — módulos, rutas, dependencias y tests.
- [../docs/INVENTARIO_FUNCIONAMIENTO_SUELOSAR.md](../docs/INVENTARIO_FUNCIONAMIENTO_SUELOSAR.md) — funcionamiento pantalla por pantalla (relevado el 15/12, anterior a San Luis).

## GIS
- [architecture/gis_architecture.md](architecture/gis_architecture.md) — **leer primero para el mapa**: MapLibre es el motor de producción, dentro de Flutter.
- [gis/overview.md](gis/overview.md) — motor, renderers, selección, referencia y GPS.
- [gis/pmtiles.md](gis/pmtiles.md) — archivos, distribución por plataforma y pipeline.
- [gis/data_models.md](gis/data_models.md) — atributos, metadatos, series y PDFs; **difieren por provincia**.
- [../docs/ARQUITECTURA_GIS_MAPLIBRE_1_8_ES.md](../docs/ARQUITECTURA_GIS_MAPLIBRE_1_8_ES.md) — diseño MapLibre 1.8.0.
- [../docker/README.md](../docker/README.md) — reconstrucción del PMTiles.

## Provincias
- [Buenos Aires](gis/provinces/buenos_aires.md)
- [Santa Fe](gis/provinces/santa_fe.md)
- [Córdoba](gis/provinces/cordoba.md)
- [San Luis](gis/provinces/san_luis.md) — composición de series en curso, sin commitear.

## Plataformas
- [../docs/ANDROID_RELEASE_MAP_DATA_1_8_ES.md](../docs/ANDROID_RELEASE_MAP_DATA_1_8_ES.md) — entrega bajo demanda (escrito para 1.8.0).
- [platforms/android.md](platforms/android.md) — flavors, módulos on-demand, builds.
- [platforms/windows.md](platforms/windows.md) — build, instalador y actualizador.
- [platforms/web.md](platforms/web.md) — qué es (y qué no) "web" en este repositorio.

## Integraciones
- [integrations/sync.md](integrations/sync.md) — Supabase, vinculación y cola.
- [integrations/analytics.md](integrations/analytics.md) — Firebase y métricas de Windows.

## Desarrollo, releases y restricciones
- [procedures/before_changes.md](procedures/before_changes.md) — **qué revisar y qué autorizaciones pedir** antes de tocar el mapa, compilar o publicar.
- [procedures/acceptance_test.md](procedures/acceptance_test.md) — prueba pendiente desde una sesión nueva de Claude Code.
- [../docs/DESARROLLO_Y_PRUEBAS_1_8_ES.md](../docs/DESARROLLO_Y_PRUEBAS_1_8_ES.md) — entorno y pruebas.
- [../README-SECURITY.md](../README-SECURITY.md) — claves y credenciales.
- `../AGENTS.md` y `../CLAUDE.md` — instrucciones locales para agentes (ignoradas por Git).

## Decisiones y problemas
- [decisions/DECISIONS.md](decisions/DECISIONS.md) — decisiones con ID.
- [known_issues/KNOWN_ISSUES.md](known_issues/KNOWN_ISSUES.md) — fallos y riesgos abiertos.
- [audit/OPEN_QUESTIONS.md](audit/OPEN_QUESTIONS.md) — contradicciones y vacíos.

## Auditoría y mantenimiento
- [README.md](README.md) — búsqueda, validación y mantenimiento.
- [KNOWLEDGE_RULES.md](KNOWLEDGE_RULES.md) — estados y trazabilidad.
- [audit/DOCUMENT_INVENTORY.md](audit/DOCUMENT_INVENTORY.md) — inventario de todos los documentos.
- [audit/FINAL_REPORT.md](audit/FINAL_REPORT.md) — informe de implementación y pruebas.
