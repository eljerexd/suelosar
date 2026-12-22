# Inventario de documentos

**Estado:** VERIFIED (existencia y ubicación); el estado de cada fila es el del documento
**Última verificación:** 2026-12-21

Alcance: Markdown y texto propios del repositorio. Excluidos: `build/`, `.dart_tool/`,
`node_modules/`, temporales, `CMakeLists.txt` y las guías de `docs/suelosar_knowledge_guides/`
(son la especificación de este trabajo). Los informes históricos se revisaron por encabezados y
veredictos, no completos.

Acciones: **I** indexar, **C** conservar, **R** revisar, **M** complementar, **P** dejar pendiente.

## Raíz e instrucciones

| Ruta | Título | Área | Resumen y alcance | Evidencia | Estado | Observaciones | Acción |
|---|---|---|---|---|---|---|---|
| `AGENTS.md` | AI Development Guidelines | Reglas | Reglas para agentes; todo el repo (local, ignorado) | `lib/gis/`, batch | CONFLICT | C-01, C-02 | I, R |
| `CLAUDE.md` | CLAUDE.md | Reglas | Migración GIS, Windows, builds (local, ignorado) | ídem | CONFLICT | C-01, C-02, C-05 | I, R |
| `PROJECT.md` | SuelosAR | Arquitectura | Visión y reglas | `lib/` | CONFLICT | C-04, C-06 | I, R |
| `README.md` | SuelosAR | General | Presentación y comandos | `pubspec.yaml` | CONFLICT | C-03, C-04 | I, R |
| `README-SECURITY.md` | Seguridad local | Seguridad | Firma y configuración local | `android/app/build.gradle.kts` | VERIFIED | Coherente con Gradle | I, C |
| `log.txt` | (log) | Otro | Salida de herramientas | — | HISTORICAL | No es documentación | C |

## GIS, datos y plataformas

| Ruta | Título | Área | Resumen y alcance | Evidencia | Estado | Observaciones | Acción |
|---|---|---|---|---|---|---|---|
| `docs/INVENTARIO_FUNCIONAMIENTO_SUELOSAR.md` | Inventario de funcionamiento | Arquitectura | App completa, 15/12 (sin rastrear) | `lib/` | HISTORICAL | C-04, C-11 | I, M |
| `docs/ARQUITECTURA_GIS_MAPLIBRE_1_8_ES.md` | Arquitectura GIS 1.8.0+22 | GIS | Motor y variantes | `lib/gis/` | HISTORICAL | Mecánica vigente; 3 provincias | I, C |
| `docs/ANDROID_RELEASE_MAP_DATA_1_8_ES.md` | Android y datos provinciales | Android | Flavors, módulos, AAB | `android/` | HISTORICAL | Versión antigua | I, C |
| `docs/DESARROLLO_Y_PRUEBAS_1_8_ES.md` | Desarrollo y pruebas | Desarrollo | Entorno, pruebas, reglas | batch, tests | HISTORICAL | Dice rama estable `main` | I, C |
| `docs/AUDITORIA_DOCUMENTACION_1_8_20261108_ES.md` | Auditoría documental | Auditoría | Inventario del 08/11 | — | HISTORICAL | C-07 | C |
| `docs/GIS_RENDER_OPTIMIZATION_20261103_ES.md` | Optimización de render | GIS | Medición FlutterMap | — | HISTORICAL | No comparable con MapLibre | I, C |
| `docs/LOCAL_GIS_RELEASE_BENCHMARK.md` | Benchmark local | GIS | Entry point de benchmark | `tool/benchmarks/` | UNVERIFIED | — | I |
| `docs/maplibre_native_alpha_acceptance_20261104.md` | Aceptación alpha | GIS | Dictamen previo a 1.8.0 | — | HISTORICAL | Se declara histórico | C |
| `docker/README.md` | GIS pipeline | Datos | Reconstrucción PMTiles (BA) | `docker/*.sh` | UNVERIFIED | Scripts con cambios sin commitear | I, R |
| `docker/PERFORMANCE.md` | LOD performance | Datos | Medición 29/06, 2.274 polígonos | — | HISTORICAL | Capa anterior | I, C |
| `docker/input/README.md` | Original shapefile | Datos | Qué colocar en input | `docker/` | UNVERIFIED | — | C |
| `keys/README.md` | Claves de firma | Seguridad | Dónde va el keystore | `.gitignore` | VERIFIED | — | I, C |
| `ios/Runner/Assets.xcassets/LaunchImage.imageset/README.md` | Launch Screen Assets | iOS | Plantilla Flutter | — | UNVERIFIED | Sin valor propio | C |

## Sincronización, Supabase y analítica

| Ruta | Título | Área | Resumen y alcance | Evidencia | Estado | Observaciones | Acción |
|---|---|---|---|---|---|---|---|
| `docs/synchronization_phase3.md` | Sync fase 3 | Sync | Cola ↔ Supabase | `lib/sync/` | HISTORICAL | — | I, C |
| `docs/synchronization_phase5.md` | Sync fase 5 | Sync | Vinculación | `supabase/migrations/` | HISTORICAL | Hay migraciones posteriores | I, C |
| `docs/synchronization_phase6.md` | Sync fase 6 | Sync | Historial inicial | `lib/sync/initial_history_sync.dart` | HISTORICAL | — | I, C |
| `docs/SUPABASE_SYNC_E2E_AND_PAIRING_DIAGNOSTICS.md` | E2E y vinculación | Sync | Diagnóstico 26/11 | `integration_test/` | HISTORICAL | — | I, C |
| `docs/SUPABASE_LOCAL_PAIRING_SQL_QA_20261126.md` | Pairing SQL QA | Sync | Harness PostgreSQL | `tool/sync_pg_harness/` | HISTORICAL | — | I, C |
| `docs/SUPABASE_HOSTED_QA_XIAOMI.md` | Hosted QA APK | Sync/QA | APK de solo lectura | flavor `hostedQa` | UNVERIFIED | — | I |
| `docs/SUPABASE_HOSTED_QA_SYNC_XIAOMI.md` | Hosted Sync QA | Sync/QA | Variante aislada | flavor `hostedQaSync` | UNVERIFIED | — | I |
| `supabase/diagnostics/README.md` | Diagnósticos | Sync | SQL de solo lectura | `supabase/diagnostics/` | UNVERIFIED | — | I |
| `docs/analytics_and_crashlytics.md` | Analytics | Analítica | Eventos y privacidad | `lib/analytics/` | UNVERIFIED | Solo arquitectura contrastada | I |

## Windows: actualizador y QA (prefijo `docs/`)

Área Windows. Alcance: versiones 1.8.x. Evidencia: `lib/services/windows_*`, `test/services/`.
Todos son informes fechados: estado **HISTORICAL**, acción **C** (indexados en el catálogo).

| Ruta | Título / resumen | Observaciones |
|---|---|---|
| `docs/WINDOWS_UPDATE_PHASE1.md` | Infraestructura del updater | Útil para orientarse |
| `docs/WINDOWS_UPDATE_PHASE2A.md` | Indicador y popup | Útil para orientarse |
| `docs/WINDOWS_BUILD_AWARE_UPDATES_20261114_ES.md` | Comparación por build | — |
| `docs/WINDOWS_DIFFERENTIAL_UPDATE_TRANSITION_1_8_1_20261114_ES.md` | Transición diferencial | — |
| `docs/WINDOWS_DIFFERENTIAL_UPDATER_QA_STATUS_20261115_ES.md` | Estado QA | — |
| `docs/WINDOWS_DIFFERENTIAL_UPDATER_QA_CONTINUATION_20261115_ES.md` | Continuación QA | — |
| `docs/WINDOWS_DIFFERENTIAL_UPDATER_HYPERV_QA_20261115_ES.md` | QA Hyper-V | — |
| `docs/WINDOWS_DIFFERENTIAL_UPDATER_HYPERV_MIGRATION_20261115_ES.md` | Migración 1.8.0 → 1.8.1+26 | — |
| `docs/WINDOWS_DIFFERENTIAL_VMCONNECT_RETRY_20261115_ES.md` | Reintento de acceso a VM | Muy puntual |
| `docs/WINDOWS_DIFFERENTIAL_UPDATER_FINAL_QA_20261115_ES.md` | QA final 15/11 | "Final" fue superado |
| `docs/WINDOWS_DIFFERENTIAL_UPDATER_RELEASE_READINESS_20261115_ES.md` | Readiness 1.8.2+27 | Bloqueada |
| `docs/WINDOWS_DIFFERENTIAL_UPDATER_MANUAL_QA_PREP_ES.md` | Preparación QA manual | — |
| `docs/WINDOWS_DIFFERENTIAL_UPDATER_MANUAL_QA_RESULT_ES.md` | Resultado QA manual | Falló la aceptación (GIS) |
| `docs/WINDOWS_DIFFERENTIAL_UPDATER_FINAL_VERIFICATION_ES.md` | Verificación 1.8.2+27 | Criterios pendientes |
| `docs/WINDOWS_DIFFERENTIAL_UPDATER_FINAL_RELEASE_QA_ES.md` | QA release 1.8.2+27 | No lista para publicar |
| `docs/WINDOWS_DIFFERENTIAL_BASELINE_MISMATCH_FIX_ES.md` | Rechazo de baseline | Diagnóstico parcial |
| `docs/WINDOWS_DIFFERENTIAL_UPDATER_AUTONOMOUS_QA_FINAL_ES.md` | QA autónoma | Bloqueo externo |
| `docs/WINDOWS_GIS_MAPLIBRE_HYPERV_DIAGNOSIS_ES.md` | GIS en Hyper-V | — |
| `docs/WINDOWS_GIS_MAPLIBRE_RUNTIME_ERROR_ES.md` | Error runtime | — |
| `docs/WINDOWS_GIS_RENDERER_COMPATIBILITY_FIX_ES.md` | Fallback Vulkan | Base de DEC-003 |
| `docs/WINDOWS_VULKAN_COMPATIBILITY_NOTICE_ES.md` | Aviso de compatibilidad | — |
| `docs/WINDOWS_VULKAN_NOTICE_REDESIGN_20261116_ES.md` | Rediseño del aviso | — |
| `docs/WINDOWS_UPDATER_HIDE_VERSION_UI_ES.md` | Ocultar build en la UI | — |
| `docs/WINDOWS_UPDATER_QA_STAGING_DETECTION_FIX_ES.md` | Detección en staging | — |
| `docs/WINDOWS_UPDATER_QA_STAGING_REBUILD_ES.md` | Build QA de staging | — |
| `docs/SUELOSAR_1_8_1_RELEASE_READINESS_ES.md` | Readiness 1.8.1 | No lista |
| `docs/SUELOSAR_1_8_1_MANUAL_RELEASE_QA_ES.md` | Preparación QA manual | Pendiente de validación |
| `docs/SUELOSAR_1_8_1_FINAL_PUBLICATION_READINESS_ES.md` | Estado de publicación | No lista (anterior a la publicación que citan las notas del 18/11) |
