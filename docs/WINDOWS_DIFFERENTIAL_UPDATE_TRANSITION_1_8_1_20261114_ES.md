# Transición del updater diferencial de Windows — 1.8.1

Fecha: 2026-11-14

## Resumen

Se preparó la aplicación para la transición `1.8.1+26`: al primer inicio de Windows en 1.8.1, crea un manifiesto local con inventario y SHA-256 de los archivos instalados. La generación ocurre 30 segundos después de mostrar la aplicación, en segundo plano. La comparación de manifiestos identifica archivos agregados, modificados, removidos y sin cambios, y rechaza baselines incompatibles. **No se aplican actualizaciones diferenciales en 1.8.1.** El instalador Inno Setup completo sigue siendo el mecanismo de instalación inicial y recuperación.

La creación del manifiesto es local, no contacta Internet y no modifica preferencias, favoritos, PMTiles de caché, PDFs exportados ni otros datos del usuario. Si falla, no queda un manifiesto válido y Phase 2 tendrá que usar el Setup completo.

## Estado y protección del proyecto

- Checkout Git usado: `C:\Users\jerem\suelosar`.
- Rama: `main`.
- HEAD de partida: `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`.
- Versión anterior de `pubspec.yaml`: `1.8.0+25`.
- Los cambios concurrentes de MapLibre, Córdoba y documentación ya estaban en el árbol al comenzar y se preservaron; no se cambió de rama, no hubo reset, limpieza, commit ni push.
- El directorio de sesión `C:\Users\jerem\.codex\worktrees\5f76\suelosar` no contiene `.git`; el checkout verificable es el anterior.
- No se instaló ni ejecutó un Setup en el host. No se creó una release/tag, y no se publicó ni subió ningún archivo.

## Fase 0: auditoría de instalación y datos

### Versiones y destino de distribución

- Release público de `eljerexd/Web-SuelosAR`: `v1.8.0`, Setup legado `SuelosAR-Setup-1.8.0.exe`, 700.936.729 bytes.
- Android público 1.8.0: versionCode 22, según la documentación de release del repositorio.
- Ejecutable Windows instalado: `C:\Program Files\SuelosAR\suelosar.exe`, `ProductVersion=1.8.0+25`, `FileVersion=1.8.0+25`; SHA-256 `F9DA5F90F84DE4E15139FACC00D283DF5C38340965033A58565B058EFCC2F3AA`.
- `package_info_plus 10.2.1` divide `ProductVersion` por `+`; para el ejecutable instalado, `PackageInfo.version=1.8.0` y `buildNumber=25`.
- Build elegido para la transición: `1.8.1+26`. Es el siguiente después del ejecutable Windows local (+25) y es superior al versionCode Android público (22). No se encontró un release publicado con build 26.
- El repo de distribución tiene una etiqueta `1.8.1` sin prefijo `v`, que apunta al commit `398c6f723d73b8e3aec576f8602b54a1051c8a64`, pero no hay un release publicado con ese tag. No se movió ni reutilizó esa etiqueta. La secuencia de publicación deberá usar y revisar el tag/versionado convenido antes de publicar.

### Inventario

Inventario leído de la instalación real en `C:\Program Files\SuelosAR\`: **420 archivos, 749.883.295 bytes**.

| Clase | Ubicación observada | Tratamiento |
|---|---|---|
| Ejecutables de app y helper | `suelosar.exe`, `suelosar_update_helper.exe` | Archivos de aplicación administrados por Setup/updater. |
| DLL de Flutter, plugins y nativos | `flutter_windows.dll`, `*_plugin.dll`, `maplibre-native-c.dll`, `pdfium.dll`, `rhttp.dll`, entre otras | Dependencias de la aplicación, clasificadas y hasheadas. |
| Runtime Flutter | `data/app.so`, `data/flutter_assets/` | Recursos/runtime empaquetados, administrados. |
| PMTiles | `data/buenos_aires_pmtiles/`, `data/cordoba_pmtiles/`, `data/flutter_assets/assets/maps/` | Recursos offline de la app; permanecen incluidos en el Setup completo. |
| PDFs | `data/flutter_assets/assets/pdfs/`, `pdfs_cordoba/`, `pdfs_santa_fe/` | Recursos offline de la app; no son archivos temporales del updater. |
| Metadatos y recursos estáticos | JSON, imágenes, manifiestos Flutter y recursos de `data/flutter_assets/` | Recursos de aplicación. |
| Metadatos del desinstalador | `unins000.exe`, `unins000.dat` | Excluidos del manifiesto diferencial. No se borran ni se modifican desde la app. |
| Archivos no reconocidos en la instalación | Cualquier otro archivo fuera de las rutas/clases reconocidas | Se inventarían como `unmanaged`; no se consideran removibles por el updater. |

Datos encontrados fuera de Program Files:

| Tipo | Ubicación observada | Tamaño/estado |
|---|---|---:|
| Preferencias de SharedPreferences | `%APPDATA%\com.example\suelosar\shared_preferences.json` | 33.384 bytes; contiene configuración y estado de usuario. |
| Base local MapLibre | `%APPDATA%\com.example\suelosar\maplibre_native.db` | 54.677.504 bytes. |
| Caché/archivo de mapas | `%APPDATA%\com.example\suelosar\suelosar_maps\...pmtiles` | 171.770.615 bytes. |
| Descargas y confirmaciones del updater | `%LOCALAPPDATA%\SuelosAR\Updates` y `UpdateConfirmations` | Directorios presentes y vacíos al inspeccionarlos. |
| Futuro manifiesto local | `%LOCALAPPDATA%\SuelosAR\Manifests\installation-manifest.json` | Nueva ruta separada de preferencias y cachés. |
| Exportaciones del usuario | Ubicación elegida por el usuario al exportar | No se descubrieron dentro de la carpeta de instalación; no se incluirán por rutas absolutas. |

`SetupSuelosAR.iss` conserva el AppId `{C7098677-ADDE-4FE4-A0FA-E24AC63B3CD0}`, instala en `{autopf}\SuelosAR`, cierra aplicaciones en uso con Restart Manager y copia el payload de build recursivamente. No tiene una regla general para borrar archivos desconocidos. No se verificó el comportamiento instalando 1.8.1 sobre el host.

El código actual sí contiene el handoff al helper nativo y este está instalado; el servicio verifica el ejecutable/helper y el hash antes del handoff. No se debe confundir ese código con validación de una actualización 1.8.0→1.8.1 en este equipo: la prueba de instalación sobre la instalación actual no se ejecutó. Se conserva como limitación pendiente la validación de permisos/UAC y del upgrade real.

## Fase 1 implementada

### Versión y migración

`pubspec.yaml` quedó en `1.8.1+26`. No se hizo build Android ni se modificaron sus artefactos. Android heredaría versionCode 26 si se compilara; el último versionCode público comprobado es 22.

La instalación existente conserva ruta y AppId. La instalación completa reemplaza los archivos de aplicación de su payload; los datos de usuario encontrados están fuera de esa ruta. La migración se genera al primer arranque de 1.8.1, no por el mero éxito de descarga. Hasta que el archivo final se escribe y valida, la instalación no se considera migrada.

### Manifiesto local

Implementado en `lib/services/windows_installation_manifest.dart` y llamado desde `lib/main.dart` solamente en Windows, fuera del modo preview y cuando el `ProductVersion` indica 1.8.1. La generación espera 30 segundos tras `runApp` y no bloquea el hilo de UI.

El esquema v1 contiene:

- `app_version` y `build_number` por separado;
- `platform=windows-x64`, renderer y `schema_version`;
- `compatibility_id=suelosar-windows-x64-v1` e identidad aleatoria de instalación;
- timestamp UTC;
- rutas relativas con `/`, tamaño, SHA-256, clasificación y `managed_by_updater` por archivo.

Se enumeran archivos instalados reales, no el directorio de build. Se resuelven enlaces y se ignoran los que salen de la raíz. No se incluyen metadatos de Inno (`unins*.exe/.dat/.msg`). Las rutas de aplicación conocidas quedan administradas; los archivos desconocidos o linker `.lib/.exp` se registran como no administrados. Los hashes se calculan por stream. El JSON se escribe en un temporal dentro del mismo directorio, se fuerza a disco y se renombra al destino. Un fallo no devuelve éxito ni produce un manifiesto válido.

La llamada de migración está limitada a `1.8.1`; el updater de 1.8.1 todavía no descarga ni aplica deltas. Las comparaciones de preparación usan solo archivos administrados, distinguen nuevos/modificados/removidos/sin cambios, y clasifican esquema, plataforma, compatibilidad o mínimo de versión incompatible. Los archivos desconocidos nunca aparecen como removals.

### Setup completo y recuperación

El Setup completo existente continúa disponible y no se reemplazó por el delta. La ausencia o invalidez del manifiesto significa que no hay baseline elegible; Phase 2 deberá mantener el fallback al Setup completo. No se implementó aplicación diferencial, borrado de archivos del usuario ni reemplazo transaccional en esta fase.

## Build y prueba de Setup en Sandbox

Para proteger el `build/` preexistente del repo, el build Windows se hizo desde un snapshot selectivo bajo `%TEMP%`, con `assets/`, `lib/`, `windows/`, `pubspec.yaml`, el lockfile y package config. Se verificó SHA-256 idéntico para `pubspec.yaml`, `lib/main.dart`, `lib/services/windows_installation_manifest.dart` y `windows/runner/update_helper.cpp` antes del build final. No se cambió el directorio Release original.

| Comando/etapa | Resultado |
|---|---|
| `flutter build windows --release --no-pub --build-dir ...` | Exit 64; Flutter no admite `--build-dir`. No se inició compilación. |
| Primer snapshot completo por `robocopy` | Interrumpido al superar 17,9 GB de lectura/escritura; exit reportado `-1`; el snapshot parcial quedó en `%TEMP%\SuelosAR-1.8.1-26-validation-source`. El intento de borrarlo fue bloqueado por la política de seguridad de archivos. No se tocó el checkout. |
| Primer `flutter build windows --release --no-pub ...` en snapshot | Exit 1 por enlaces de plugins ya existentes en `windows/flutter/ephemeral`. Log de Flutter: `%TEMP%\SuelosAR-1.8.1-26-build-input\flutter_01.log`. |
| `flutter build windows --release --no-pub ...` en snapshot sin `windows/flutter/ephemeral` | Exit 1 después de 476,3 s porque faltaba `.dart_tool/package_graph.json`; llegó a compilar dependencias nativas. |
| `flutter pub get --offline` en snapshot aislado | Exit 0; lockfile sin cambios y se generó `package_graph.json`. |
| Reintento `flutter build windows --release --no-pub --dart-define=SUelosAR_MAPLIBRE_NATIVE=true --dart-define-from-file=<config local>` | Exit 0 en 214,8 s. Artefacto `suelosar.exe` ProductVersion/FileVersion `1.8.1+26`, SHA-256 `AA365ED588528ADA81C7BF502265E0BE8E1043A744E77247BB415911248DE826`. Helper presente, SHA-256 `19B6E748A0501B79F2CEB6B4F7DC10C7355AAF8144F87ED4BEA2A71F2A1FE5DC`. Release output: 436 archivos, 808.296.320 bytes. |
| Primera compilación Inno Setup 7 | Exit 1 (ISCC exit 2): `VersionInfoProductVersion=1.8.1+26` era inválido porque ese campo necesita cuatro componentes numéricos. |
| `flutter test --no-pub test/services/windows_update_service_test.dart` tras corregir Inno | Exit 0; 59 pruebas. |
| Recompilación Inno Setup 7.1.0 tras usar `VersionInfoProductVersion=1.8.1.26` | Exit 0 en 108,937 s. Setup: `SuelosAR-Setup-1.8.1+26.exe`, 700.948.605 bytes, ProductVersion/FileVersion `1.8.1+26`, SHA-256 `0C7ED6B04C7FD6B8597B18E42BB7931DC70ACC8C8A8E37D2FC35D1516FBF0D89`. Sin firma Authenticode. |
| Prueba upgrade en Windows Sandbox | No completada: el baseline 1.8.0 se copió en la VM y se prepararon preferencias/datos de prueba, pero Application Control bloqueó la ejecución del Setup sin firmar desde el folder mapeado. El Setup no se ejecutó y no se generó manifiesto. No se relajó la política. Log del intento: `%TEMP%\SuelosAR-1.8.1-26-sandbox-evidence\sandbox-results.txt`. La VM de prueba se cerró. |

## Fase 2 preparada, no activada

Para 1.8.2, publicar en el repo de distribución un manifiesto remoto versionado y un paquete diferencial con tamaños, SHA-256, paths relativos, versión/build objetivo, mínimo baseline, schema y compatibilidad. La comparación Dart local ya prepara las cuatro categorías; falta definir y probar el contrato remoto definitivo.

Antes de reemplazar archivos, Phase 2 deberá descargar a staging, verificar tamaño y SHA-256 de cada archivo, validar todo el conjunto, comprobar que SuelosAR esté cerrado y que el proceso tenga permisos, respaldar archivos administrados que serán sustituidos/removidos, aplicar cambios, verificar instalación y arranque, y escribir el manifiesto nuevo solo al final. Cada fallo deberá restaurar archivos y manifest anterior u ofrecer el Setup completo. Ninguna ruta ausente del manifiesto remoto se borrará salvo que esté explícitamente enumerada como archivo administrado obsoleto. El Setup entero seguirá siendo permanente para instalaciones nuevas, baselines incompatibles y recuperación.

No se habilitó ningún camino diferencial en el servicio de actualización 1.8.1.

## Validación

Comandos ejecutados desde `C:\Users\jerem\suelosar`:

| Comando | Exit | Resultado |
|---|---:|---|
| `dart format lib/services/windows_installation_manifest.dart test/services/windows_installation_manifest_test.dart lib/main.dart` | 0 | Formato de archivos nuevos/cambiados. |
| `flutter test --no-pub test/services/windows_installation_manifest_test.dart` | 0 | 6/6: inventario/hash, escritura/lectura atómica, paths/schema, cuatro clases de diff, incompatibilidad y migración idempotente. |
| `flutter test --no-pub test/services/windows_update_service_test.dart` | 0 | 59 pruebas; incluye comparación SemVer/build, tags legacy, asset/checksum exacto, HTTP y checksum. |
| `flutter test --no-pub test/services/windows_update_indicator_controller_test.dart` | 0 | 27 pruebas. |
| `flutter test --no-pub test/services/windows_update_success_confirmation_test.dart` | 0 | 9 pruebas. |
| `flutter test --no-pub test/windows_build_configuration_test.dart` | 0 | 1 prueba. |
| `flutter analyze --no-pub` sobre manifiesto, updater, `main.dart` y tests relacionados | 0 | Sin problemas. |
| `git diff --check` | 0 | Sin errores de whitespace/conflict markers. |

Durante el desarrollo, el primer intento del test de manifiesto falló por un tipo nullable y luego por una ruta de fixture que no correspondía al directorio real `data/flutter_assets`; se corrigieron y la ejecución final pasó. No se corrió la suite completa.

El build de Release y el empaquetado Inno sí se completaron en un snapshot aislado y produjeron los metadatos esperados. No se ejecutaron el helper de actualización ni el Setup en el host. La generación del manifiesto pasó pruebas unitarias con árboles pequeños, pero no se midió el tiempo de hash ni se validó contra los 420 archivos instalados. La prueba de upgrade en Sandbox queda bloqueada por Application Control porque el Setup no está firmado; la opción segura pendiente es preparar un instalador firmado por el mecanismo normal de release y repetirlo en VM descartable, sin deshabilitar la política de control.

### Auditoría complementaria de la instalación 1.8.0

Después de redactar la sección anterior se generó, desde el snapshot de validación `%TEMP%\SuelosAR-1.8.1-26-build-input2`, un inventario de solo lectura sobre `C:\Program Files\SuelosAR`. No se llamó a `ensureTransitionBaseline()` ni se escribió en AppData: el JSON es evidencia de auditoría bajo `%TEMP%\SuelosAR-1.8.1-26-sandbox-evidence\installed-1.8.0-audit-only.json`.

- Versión observada: `1.8.0+25`; renderer: `maplibre-native`.
- Registros inventariados: 436; 432 administrados por la aplicación y 4 no administrados.
- Suma de tamaños registrados: 808.246.538 bytes.
- SHA-256 del JSON de auditoría: `A53CA33742C00A81FBC617C8BDDE143CEBD95F1E4C37080668B4B619E0B5A5CE`.
- El comando intentado fue `flutter test --no-pub test/real_installed_manifest_audit_test.dart` desde el snapshot. El JSON de salida existe y contiene el inventario, pero el exit code y stdout completos de esa invocación no quedaron preservados; por eso se registra como evidencia generada, no como una prueba con resultado de proceso verificado. El tiempo de hash tampoco quedó registrado.

Este inventario no equivale a migrar la instalación ni valida un upgrade: inspecciona 1.8.0 con código de la transición, no escribe el manifiesto de la aplicación y no ejecuta Setup. También explica la diferencia con el conteo anterior de 420 elementos: aquel fue una inspección preliminar de la carpeta y el JSON actual contiene 436 archivos recorridos; no se debe combinar ambos conteos como si midieran la misma enumeración.

El snapshot parcial de 17,9 GB y los snapshots/builds de validación están bajo `%TEMP%` (rutas detalladas arriba). El borrado recursivo del primer snapshot fue rechazado por la política automática de seguridad; se preservó ese árbol y no se intentó rodear el bloqueo. No se modificó ningún directorio de build preexistente del checkout.

## Archivos modificados por esta fase

- `pubspec.yaml` — versión transición `1.8.1+26`.
- `lib/services/windows_installation_manifest.dart` — inventario, schema, hashes, migración y comparación de manifests.
- `lib/main.dart` — inicio diferido y aislado del migrador solo para Windows 1.8.1.
- `SetupSuelosAR.iss` — versión fija numérica del producto para Inno; necesario para que `1.8.1+26` compile.
- `test/services/windows_installation_manifest_test.dart` — pruebas del manifiesto y comparación.
- `test/services/windows_update_service_test.dart` — expectativa de `VersionInfoProductVersion` numérica.
- Este informe.

No se cambió Android, el helper/instalador, la aplicación diferencial, el original fuera del checkout Git activo, ni los archivos concurrentes de GIS/Córdoba. No hubo publicación.

## Dictamen

La transición 1.8.1 está implementada en código con baseline local y preparación de comparación. La migración real sobre una instalación 1.8.0 y su preservación de datos todavía necesitan validación en un Sandbox/VM Windows. Phase 2 permanece inactiva y requiere completar el contrato remoto y pruebas transaccionales antes de habilitar deltas.

`WINDOWS DIFFERENTIAL UPDATE TRANSITION 1.8.1 IMPLEMENTED — PHASE 2 PREPARED`
