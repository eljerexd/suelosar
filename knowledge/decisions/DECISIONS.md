# Decisiones técnicas

**Estado:** VERIFIED (cada decisión cita su respaldo)
**Última verificación:** 2026-12-21

Solo decisiones con evidencia de adopción. Las recomendaciones no van aquí.

## DEC-001 — Offline primero
- **Estado:** vigente. **Contexto:** uso en campo. **Decisión:** toda función debe operar sin
  Internet; lo online es opcional. **Consecuencias:** mapas y PDFs locales; sync opcional.
- **Fuentes:** `AGENTS.md`, `PROJECT.md`.

## DEC-002 — MapLibre Native en producción con fallback FlutterMap
- **Estado:** vigente. **Contexto:** migración escalonada del motor. **Decisión:** Android
  producción usa MapLibre (1.8.0); FlutterMap se conserva. **Consecuencias:** dos motores que
  mantener; paridad no demostrada.
- **Fuentes:** `AGENTS.md` ("Current Status"), `lib/gis/engine/gis_renderer_selection.dart`, `build_googleplay.bat`.

## DEC-003 — Selección automática en Windows, sin selector
- **Estado:** vigente (nota del 18/11/2026). **Contexto:** equipos sin Vulkan utilizable.
  **Decisión:** probar Vulkan y caer a FlutterMap, con aviso único.
- **Fuentes:** `CLAUDE.md`, `AGENTS.md`, `docs/WINDOWS_GIS_RENDERER_COMPATIBILITY_FIX_ES.md`.

## DEC-004 — `gis_repository.dart` protegido
- **Estado:** vigente. **Decisión:** solo se toca por bug demostrado.
- **Nota:** `a6f0b0a` lo modificó durante la integración de San Luis; el motivo no está documentado.
- **Fuentes:** `CLAUDE.md`, `AGENTS.md`.

## DEC-005 — PMTiles provinciales on-demand en Android
- **Estado:** vigente para Buenos Aires, Santa Fe y Córdoba en el AAB (el APK los incluye, ver [pmtiles](../gis/pmtiles.md)); San Luis queda como asset base
  hasta definir alojamiento.
- **Fuentes:** `pubspec.yaml`, `lib/gis/san_luis_province_config.dart`.

## DEC-006 — Actualizador con diferencial y Setup de recuperación
- **Estado:** vigente; validación real pendiente. **Decisión:** verificar baseline y hashes;
  no debilitar protecciones; destino mínimo `1.8.1+N` posterior al baseline.
- **Fuentes:** `AGENTS.md` (nota del 18/11), `lib/services/windows_differential_update.dart`.

## DEC-007 — Compilar siempre con la configuración de Supabase
- **Estado:** vigente. **Consecuencias:** un build sin el archivo queda sin sincronización.
- **Fuentes:** `AGENTS.md`, `CLAUDE.md`, `scripts/build_android_release.ps1`.

## DEC-008 — San Luis sin series inventadas
- **Estado:** vigente. El trabajo sin commitear toma la composición de las Cartas de Suelos y, donde la publicación no informa o discrepa, no muestra porcentaje. **Decisión:** no se inventan series ni porcentajes.
- **Fuentes:** `lib/gis/san_luis_province_config.dart`.

## DEC-009 — Versiones y publicación solo con autorización
- **Estado:** vigente desde el 21/12/2026. **Contexto:** instrucciones incompatibles sobre
  numeración (C-01). **Decisión:** no modificar `versionName` ni `versionCode` sin autorización;
  los builds de desarrollo y pruebas no incrementan; en un release se propone la numeración y se
  espera la autorización; nunca publicar ni distribuir sin autorización.
- **Consecuencias:** reemplaza la regla de incrementar antes de cada compilación.
- **Fuentes:** decisión del usuario; `AGENTS.md` ("Application Build Numbering"), `CLAUDE.md` ("Numeración de compilaciones"), `README.md`.

## DEC-010 — Commit, push, builds, instalaciones y publicaciones solo con autorización
- **Estado:** vigente. **Origen:** instrucciones del usuario del 21/12/2026 (encargo de la base de
  conocimiento y mensajes posteriores); incorporado a `CLAUDE.md` el 21/12; antes no figuraba allí ni en `AGENTS.md` o `PROJECT.md`
  en lo relativo a commit y push.
- **Decisión:** cada una de estas acciones requiere autorización explícita del usuario: commit,
  push, compilar binarios de distribución, instalar en un dispositivo o instalar/quitar
  dependencias, publicar o distribuir. Autorizar una no autoriza las demás.
- **Fuentes:** instrucción del usuario; `CLAUDE.md` ("Autorizaciones"); versiones en DEC-009.

## DEC-011 — La consolidación de MapLibre como renderizador principal no está finalizada
- **REEMPLAZADA** el mismo día por DEC-012. Se conserva como antecedente.
- **Estado:** reemplazada (rigió el 21/12/2026). **Origen:** decisión del usuario.
- **Decisión:** las reglas de migración siguen vigentes. MapLibre está integrado dentro de Flutter; no
  lo reemplaza, y lo pendiente es selección, configuración y validación del renderer. Se distingue lo implementado en código de
  lo validado en binarios de distribución. Android producción está configurado para MapLibre;
  Windows lo usa como principal con fallback a FlutterMap; beta usa FlutterMap a propósito; sin el
  define se usa FlutterMap. No se elimina FlutterMap ni se asume MapLibre en todos los entornos.
- **Criterio de finalización:** paquetes de producción correctamente generados y funcionamiento
  real verificado en Android y Windows, incluido el fallback.
- **Antecedente resuelto:** los APK del 15/12 salieron de un comando sin flavor ni define (KI-11).
- **Fuentes:** decisión del usuario; `CLAUDE.md` ("Estado actual del plan"); [gis/overview.md](../gis/overview.md).

## DEC-012 — MapLibre es el motor de producción; no hay migración pendiente
- **Estado:** vigente. **Origen:** aclaración del usuario (21/12/2026). Reemplaza a DEC-011.
- **Decisión:** MapLibre está implementado y en producción desde hace tiempo, en `main` y `beta`.
  Las tareas son mantenimiento, optimización y evolución; no se abren etapas de migración ni se
  propone reemplazarlo. FlutterMap se conserva por compatibilidad. Objetivo a cuidar: el
  rendimiento con grandes cantidades de polígonos.
- **Se mantienen:** `gis_repository.dart` protegido y las autorizaciones de DEC-009 y DEC-010.
- **Fuentes:** usuario; `main` (`7388ea4`) y `beta` (`a6f0b0a`); [arquitectura](../architecture/gis_architecture.md).

## DEC-013 — `beta` usa MapLibre y Android exige el define
- **Estado:** vigente desde el 21/12/2026. **Origen:** pedido del usuario.
- **Decisión:** el flavor `beta` usa MapLibre. Gradle (`prod`, `beta`, `web`) y CMake (Windows)
  detienen un build sin `SUelosAR_MAPLIBRE_NATIVE`. Release exige `true`; `false` queda para Debug
  y Profile. El fallback automático a FlutterMap por hardware sin Vulkan se conserva. Los batch
  comprueban la fecha del artefacto y no borran nada.
- **Fuentes:** `android/app/build.gradle.kts`, `scripts/build_android_release.ps1`,
  `windows/check_maplibre_define.cmake`, `scripts/verify_build_artifact.ps1`,
  `test/android_build_configuration_test.dart`.

## DEC-014 — Mantener la base es parte del cierre de cada tarea importante
- **Estado:** vigente desde el 21/12/2026. **Origen:** pedido del usuario.
- **Decisión:** al cerrar una tarea importante, Claude actualiza la documentación afectada sin
  recordatorio ni permiso por archivo, dentro del alcance de la tarea. No amplía ninguna
  autorización de DEC-009 ni DEC-010.
- **Consecuencias:** es una instrucción, no un control automático: `validate` comprueba
  estructura y enlaces, no que el contenido esté al día.
- **Fuentes:** `CLAUDE.md`, `AGENTS.md`, `knowledge/README.md`.
