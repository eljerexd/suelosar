# Actualizaciones de Windows con comparación por build

Fecha: 2026-11-14

## Resultado

El updater compara primero la versión SemVer y, si coincide, compara el número de build numérico. Así `1.8.0+26` se ofrece a una instalación `1.8.0+25`; los tags heredados sin `+build` siguen usando la precedencia SemVer y nunca se consideran un build más nuevo por sí solos.

La abstracción `UpdateVersion` rechaza builds no numéricos, inconsistentes o mayores que 65535. Ese límite coincide con el cuarto componente de la versión fija de Windows y con el límite aplicado por el script del instalador. Si el remoto tiene la misma versión SemVer pero falta el build local necesario para compararlo, el servicio devuelve un error de versión no comparable: no afirma que esté actualizado ni supone que existe una actualización.

## Valores Windows comprobados

La instalación consultada por el registro está en `C:\Program Files\SuelosAR\`. Su `suelosar.exe` tiene:

- `ProductVersion`: `1.8.0+25`
- `FileVersion`: `1.8.0+25`
- `DisplayVersion` del desinstalador: `1.8.0`
- SHA-256 del ejecutable: `F9DA5F90F84DE4E15139FACC00D283DF5C38340965033A58565B058EFCC2F3AA`

El paquete resuelto `package_info_plus 10.2.1`, en `package_info_plus_windows.dart`, lee `ProductVersion` del ejecutable de Dart y separa el texto por `+`: el primer componente va a `PackageInfo.version` y el segundo a `PackageInfo.buildNumber`. Para el ejecutable instalado inspeccionado, el mapeo es `version=1.8.0` y `buildNumber=25`. El updater ahora compone esos dos campos en `1.8.0+25`; no supone que `.version` incluya el sufijo.

La lectura anterior se verificó inspeccionando la implementación resuelta del plugin y los metadatos del ejecutable instalado. No se lanzó la aplicación ni se invocó `PackageInfo.fromPlatform()` dentro de SuelosAR durante esta validación.

## Comparación y releases

`UpdateVersion.compareRemoteToInstalled` implementa estas reglas:

| Instalada | Remota | Resultado |
|---|---|---|
| `1.8.0+25` | `1.8.0+26` | Actualización disponible |
| `1.8.0+25` | `1.8.0+25` | Al día |
| `1.8.0+25` | `1.8.1+26` | Actualización disponible |
| `1.8.1+26` | `1.8.0+99` | Al día; SemVer tiene prioridad |
| `1.8.1+26` | `1.8.1+25` | Al día |
| `1.8.1+26` | `1.9.0+1` | Actualización disponible |

Los tags aceptados incluyen `v1.8.0+26`, `v1.8.1+27` y tags heredados como `v1.7.0` y `v1.8.0`. Los builds inválidos o fuera del rango Windows no son comparables y no se anuncian como actualización. Se conserva el endpoint estable `/repos/eljerexd/Web-SuelosAR/releases/latest` y se mantienen los filtros de draft y prerelease.

El instalador se elige por nombre exacto de versión completa:

- `SuelosAR-Setup-1.8.0+26.exe`
- `SuelosAR-Setup-1.8.0+26.exe.sha256`

El candidato `+25` no coincide con el tag `+26`. El SHA-256, el flujo de descarga, su progreso/cancelación y el handoff existente siguen activos. El script de build pasa `1.8.0+25` al nombre/`ProductVersion` del instalador y `1.8.0.25` como `VersionInfoVersion`, que el helper nativo compara contra el cuarto componente fijo.

## Cambios del updater

- `lib/services/windows_update_models.dart`: nueva comparación explícita `UpdateVersion`, parseo de build y guardas de rango.
- `lib/services/windows_update_service_io.dart`: combina los campos PackageInfo, analiza tags completos y selecciona instalador/checksum exactos.
- `lib/services/windows_update_indicator_controller.dart`: validación de releases guardados y frescos con versión/build; no convierte un resultado incomparable en “al día”.
- `lib/services/windows_update_success_confirmation.dart`, `lib/screens/home_screen.dart` y `windows/runner/update_helper.cpp`: confirmación posterior a instalación vinculada al build esperado.
- `lib/widgets/windows_update_availability_dialog.dart` y `lib/widgets/windows_update_status_indicator.dart`: muestran el build para diferenciar releases con igual SemVer.
- `tool/build_windows_installer.ps1` y `SetupSuelosAR.iss`: separan la cadena de versión pública del cuarto componente numérico que requiere el recurso PE.
- Pruebas ampliadas en `test/services/windows_update_service_test.dart`, `test/services/windows_update_indicator_controller_test.dart`, `test/services/windows_update_success_confirmation_test.dart`, `test/windows_update_status_indicator_test.dart` y `test/widgets/windows_update_success_dialog_test.dart`.

No se cambió `pubspec.yaml`, no se creó una release, no se subieron artefactos y no se generó un nuevo instalador. El helper C++ fue inspeccionado y tiene comprobaciones textuales en tests; no pudo compilarse aquí porque no se encontró `cl`, `clang++` ni `g++`. Por eso queda pendiente validar el helper en un build Windows nativo.

## Validación

Comandos ejecutados desde `C:\Users\jerem\suelosar`, con resolución offline existente:

| Comando | Resultado |
|---|---|
| `flutter test --no-pub test/services/windows_update_service_test.dart` | Exit 0; 59 pruebas |
| `flutter test --no-pub test/services/windows_update_indicator_controller_test.dart` | Exit 0; 27 pruebas |
| `flutter test --no-pub test/services/windows_update_success_confirmation_test.dart` | Exit 0; 9 pruebas |
| `flutter test --no-pub test/windows_update_status_indicator_test.dart` | Exit 0; 14 pruebas |
| `flutter test --no-pub test/widgets/windows_update_success_dialog_test.dart` | Exit 0; 5 pruebas |
| `flutter test --no-pub test/windows_build_configuration_test.dart` | Exit 0; 1 prueba |
| `flutter test --no-pub test/widgets/windows_update_preview_test.dart` | Exit 1 cuando se ejecutó sin define: 5 casos fallaron porque la vista previa exige activación explícita; no era un fallo del updater. |
| `flutter test --no-pub --dart-define=SUelosAR_UPDATE_PREVIEW=true test/widgets/windows_update_preview_test.dart` | Exit 0; 10 pruebas. |
| `flutter analyze --no-pub` seguido de las rutas Dart del updater y tests indicados | Exit 0; “No issues found” (115.9 s). |
| `dart format` sobre los archivos Dart formateables del updater (sin reescribir `home_screen.dart` ni el test de servicio preexistente) | Exit 0; 9 archivos formateados. |
| `dart format --output=none --set-exit-if-changed` sobre las rutas Dart indicadas | Exit 1: solo señaló `lib/screens/home_screen.dart` y `test/services/windows_update_service_test.dart`, que conservan formato previo distinto. No se reformataron para evitar ruido en cambios existentes. |
| `git diff --check` | Exit 0. |

Las pruebas de servicio incluyen la tabla de precedencia, parseo explícito de `v1.8.0+26`, releases heredados, metadatos inválidos, respuesta HTTP/JSON, selección de instalador exacto y checksum sidecar. No se ejecutó la suite completa.

## Estado del repositorio y límites

El directorio de sesión `C:\Users\jerem\.codex\worktrees\5f76\suelosar` no contiene metadatos Git. El checkout verificable usado para los cambios y las pruebas fue `C:\Users\jerem\suelosar`, rama `main`, HEAD `d159d15c9714ec545cd7431b6ab447d28e05e613`. No se cambió de rama, no se hizo commit ni push. El checkout tenía otros cambios de Córdoba, GIS y documentación; se dejaron intactos. Las pruebas generaron archivos dentro del directorio de caché preexistente `.dart_tool-perf-cache-on-D-20261105/`; no se limpiaron ni borraron.

No se ejecutó un build Windows del helper ni se probó una actualización end-to-end. La comparación, el filtrado de assets y la confirmación están cubiertos con pruebas Dart; la validación final de `VersionInfoVersion` y del helper requiere compilación/instalación Windows nativa.
