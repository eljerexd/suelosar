# Windows

**Estado:** VERIFIED (código y configuración; no se compiló ni instaló)
**Última verificación:** 2026-12-21
**Ámbito:** `windows/`, `SetupSuelosAR.iss`, `tool/`, `lib/services/`

## Build e instalador

1. `build_windows.bat`: Release con MapLibre y defines de Supabase.
2. `tool/build_windows_installer.ps1` + `SetupSuelosAR.iss`: Setup Inno. La versión se toma de
   `pubspec.yaml`. Requiere `tool/prerequisites/vc_redist.x64.exe` (no versionado).

Todos los PMTiles van incluidos en la instalación. **Anomalía pendiente:** la carpeta Release tiene dos copias de los de Buenos Aires, Santa Fe y Córdoba ([detalle](../gis/pmtiles.md), KI-10). Renderer: ver [gis/overview.md](../gis/overview.md).

## Actualizador

- Consulta `releases/latest` del repositorio de **distribución** `eljerexd/Web-SuelosAR`,
  distinto del de código (`lib/services/windows_update_service_io.dart`).
- Compara SemVer y build; muestra solo SemVer.
- **Tag de release sin `+build`** (`v1.8.3`, Setup `SuelosAR-Setup-1.8.3.exe`): GitHub escribe
  `+` como `%2B` y los clientes hasta `1.8.2+36` rechazan ese release. Desde la corrección del
  2026-12-22 el build del diferencial sale del nombre del manifiesto
  (`SuelosAR-Differential-Manifest-1.8.3+N-…json`); los clientes anteriores bajan el Setup completo.
- Diferencial: manifiesto y ZIP verificados por SHA-256, baseline, renderer, esquema e
  identidad de compatibilidad. El Setup completo es la recuperación.
- Destino diferencial mínimo en el código actual: estable, con build, `1.8.1` o posterior y
  estrictamente mayor que el baseline (`lib/services/windows_differential_update.dart`,
  `tool/build_windows_differential_package.dart`). Binarios compilados antes de ese cambio
  conservan el filtro anterior (nota en `AGENTS.md`).

## Límite de validación

**No afirmar que la actualización diferencial ni el rollback están validados para producción.**
Los informes disponibles (16–17/11) terminan en "no lista para publicar", fallo funcional por
GIS o bloqueo externo. Los tests automatizados no sustituyen esa prueba.
No debilitar verificaciones de baseline o hash.

## Documentos

Los ~30 `docs/WINDOWS_*.md` son informes fechados (historial de QA). Para orientarse:
`docs/WINDOWS_UPDATE_PHASE1.md`, `docs/WINDOWS_UPDATE_PHASE2A.md`,
`docs/WINDOWS_GIS_RENDERER_COMPATIBILITY_FIX_ES.md`,
`docs/WINDOWS_DIFFERENTIAL_UPDATER_MANUAL_QA_RESULT_ES.md`.

## Pendiente

Qué release está publicada hoy (no se consultó GitHub); firma Authenticode (las notas la dan por ausente).
