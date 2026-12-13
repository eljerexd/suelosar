# Estado del actualizador diferencial de Windows — 15/11/2026

## Resultado

**`WINDOWS DIFFERENTIAL UPDATER NOT READY`**

La ventana de VMConnect quedó maximizada. La implementación de actualización diferencial todavía no está conectada al flujo de producción ni tiene una aplicación transaccional probada. No se instaló ningún candidato ni se ejecutó un instalador dentro del invitado durante esta validación.

## Estado protegido

- Repositorio usado: `C:\Users\jerem\suelosar`.
- Rama: `main`.
- HEAD: `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`.
- Versión de `pubspec.yaml`: `1.8.1+26`.
- Se conservaron las modificaciones y archivos sin seguimiento que ya estaban en el árbol. No se hizo checkout, reset, clean, commit, push, merge ni publicación.
- La cuenta `JEREPC\jerem` ya era miembro de `Administradores de Hyper-V` (`S-1-5-32-578`) y el SID estaba habilitado en la sesión. No se agregó a ningún grupo.
- `Get-VM`, `Get-VMHost`, `Get-VMSwitch`, `Start-VM` y `Get-VMConnectAccess` se ejecutaron con la cuenta normal; todos devolvieron acceso. `Start-VM` avisó que la VM ya estaba ejecutándose.
- No se cambió la membresía de grupo, por lo que no se necesita cerrar/abrir sesión para recibir permisos nuevos. VMConnect abrió la consola y se maximizó a pedido; no se ingresaron credenciales.
- VM: `SuelosAR-Windows-QA`, Generation 2, 4 vCPU, 4 GiB, Default Switch, almacenamiento y checkpoints en `D:\SuelosAR-HyperV-QA`. Espacio libre observado en D: aproximadamente 313,64 GiB.
- Checkpoint creado y restaurado: `SuelosAR-Windows-QA-Baseline-20261115`, ID `b14c948c-7d94-4839-bb6a-3908bf4887b1`. La VM volvió a estado `Running`.

## Artefactos auditados

El release estable público encontrado es `v1.8.0` de `eljerexd/Web-SuelosAR`. El instalador Windows descargado para preparar la QA tiene:

- Ruta: `D:\SuelosAR-HyperV-QA\Installers\SuelosAR-Setup-1.8.0.exe`.
- Tamaño: `700936729` bytes.
- SHA-256: `2149c392ffc3809e082730e0cc946c9ffd3c0c0661307cf4a4ae2450d77c882b`.
- ProductVersion: `1.8.0`; Authenticode: `NotSigned`.
- El digest coincide con el digest del asset publicado y con el sidecar descargado.

El artefacto local 1.8.1+26 previamente encontrado (`%TEMP%\SuelosAR-1.8.1-26-build-input2\artifacts\windows-installer-retry\SuelosAR-Setup-1.8.1+26.exe`, SHA-256 `0c7ed6b04c7fd6b8597b18e42bb7931dc70acc8c8a8e37d2fc35d1516fbf0d89`) **no se reutilizó**: su construcción incluyó configuración privada. No se leyó, copió ni empaquetó `.vscode/supabase.env.json` ni credenciales.

En la auditoría inicial no se construyó un candidato nuevo porque el flujo diferencial no podía aplicar ni revertir una actualización. Durante la continuación sí se preparó un Setup de transición 1.8.1+26 saneado, detallado más abajo. Sigue sin existir un candidato diferencial 1.8.2.

## Implementación acotada y validación

Se añadió una base de esquema/staging para el futuro paquete diferencial. Valida versión/build exactos, plataforma, renderer y baseline; comprueba contra disco los bytes de todos los archivos administrados del baseline; rechaza rutas inseguras, entradas ZIP inesperadas, duplicados y tamaños/hash incorrectos; prepara archivos y listas de aplicación/retiro y conserva entradas locales no administradas. Ante un hash incorrecto limpia el subdirectorio de staging parcial. Una corrección permite archivos que se ubican directamente en la raíz del staging.

Esta base **no está cableada** a `checkForUpdates`, descarga, controlador/UI ni al auxiliar Windows. Tampoco existe todavía una transacción elevada que reemplace archivos, mantenga rollback tras interrupción, verifique el manifiesto instalado o active la recuperación por Setup. Por ello no se presenta como funcionalidad de producción.

Comandos ejecutados y resultados:

| Comando | Resultado |
|---|---|
| `flutter test --no-pub test/services/windows_installation_manifest_test.dart` | Exit 0; 6 pruebas pasaron. |
| Primera ejecución de `flutter test --no-pub test/services/windows_differential_update_test.dart` | Exit 1; descubrió errores de compilación en el parser/stager y en el test. Se conserva el intento fallido en la salida de esta sesión; no se ocultó. |
| `flutter test --no-pub test/services/windows_differential_update_test.dart` tras la corrección | Exit 0; 3 pruebas pasaron. |
| `flutter test --no-pub test/services/windows_differential_update_test.dart test/services/windows_installation_manifest_test.dart test/services/windows_update_service_test.dart` | Exit 0; 69 pruebas pasaron en la última ejecución. |
| `dart analyze lib/services/windows_differential_update.dart lib/services/windows_installation_manifest.dart lib/services/windows_update_service_io.dart lib/services/windows_update_models.dart test/services/windows_differential_update_test.dart test/services/windows_installation_manifest_test.dart test/services/windows_update_service_test.dart` | Exit 0; sin problemas. |
| `dart format --set-exit-if-changed lib/services/windows_differential_update.dart test/services/windows_differential_update_test.dart` | Exit 0; 0 archivos requirieron cambios. |
| `git diff --check` | Exit 0. |
| `flutter analyze lib/services/windows_differential_update.dart test/services/windows_differential_update_test.dart` | La salida mostró resolución de dependencias y `Analyzing...`, pero esta invocación no dejó un código de salida verificable; no se cuenta como validación. La dependencia bloqueada `archive 4.6.0` no cambió de versión; Pub actualizó su clasificación a dependencia directa en `pubspec.lock`. La verificación reproducible fue `dart analyze`, con exit 0. |

No se ejecutó la suite Flutter completa ni se usó ADB o un teléfono físico.

No se ejecutó instalación de 1.8.0/1.8.1, ni se hicieron pruebas de GIS, PDF, favoritos, manifiesto real o actualización en el invitado. La sesión PowerShell Direct requería una credencial de invitado que no estaba disponible; no se inventó ninguna. La validación de VM que sí se hizo fue de estado/configuración/acceso del host y checkpoint, no de instalación de la aplicación.

## Cambios de esta tarea

- `pubspec.yaml`: declaró `archive: ^4.6.0` directamente; la versión ya estaba resuelta en el lockfile como transitoria.
- `pubspec.lock`: solo cambió la clasificación de `archive 4.6.0` a dependencia directa; no cambió su versión/hash.
- `lib/services/windows_differential_update.dart`: parser, validación del inventario y preparación segura de staging. Todavía no se integra al camino de actualización.
- `test/services/windows_differential_update_test.dart`: 4 pruebas de seguridad de rutas, identidad del manifiesto, staging/preservación de archivos no administrados y limpieza después de un hash incorrecto.
- `lib/services/windows_installation_manifest.dart`: verificación de hashes/tamaños instalados para la parte administrada del inventario; además endurece rutas Windows reservadas y no acepta rutas con letra de unidad.

No se cambió código de renderizado GIS/MapLibre, el instalador original, archivos Android, ni otra copia del repositorio durante esta parte del trabajo.

## Pendiente para poder considerar el sistema listo

1. Definir y generar manifiesto, ZIP diferencial y checksums deterministas desde el **resultado instalado final**.
2. Integrar la selección opcional del delta y su descarga verificada, conservando Setup completo como fallback obligatorio.
3. Implementar el auxiliar Windows elevado con validación de identidad/baseline, exclusión de archivos desconocidos, journal/backups, aplicación atómica, rollback recuperable tras reinicio, verificación del resultado y actualización atómica del manifiesto.
4. Añadir pruebas adversariales para traversal/reparse points, duplicados, corrupción, interrupción y rollback, y validar el build del auxiliar.
5. Construir desde fuente saneada sin secretos y probar los escenarios 1.8.0 → 1.8.1+26 y 1.8.1+26 → 1.8.2 dentro de la VM. No se ha probado migración real, preservación de favoritos/configuración ni fallback de Setup.
6. Medir bytes realmente descargados y preparar los candidatos completos con hashes y documentación de carga.

No hubo cambios en el repositorio distinto del indicado para este trabajo; no hubo commits, pushes, cambios de rama ni publicaciones.

## Continuación: build saneado y límite de QA en invitado

### Snapshot y build de transición

- El primer intento de snapshot (`D:\SuelosAR-HyperV-QA\BuildInputs\SuelosAR-1.8.1-26-sanitized-20261115`) se detuvo al descubrir que `Copy-Item -Recurse` seguía los enlaces de `windows/flutter/ephemeral/.plugin_symlinks`. Se preservó la copia parcial; no se usará ni se borró.
- El snapshot corregido está en `D:\SuelosAR-HyperV-QA\BuildInputs\SuelosAR-1.8.1-26-sanitized-20261115-r2`. Se copiaron assets, lib y Windows excluyendo explícitamente `windows/flutter/ephemeral`, más `pubspec.yaml`, `pubspec.lock` y `analysis_options.yaml`. Comparación de SHA-256: **581 archivos, 0 discrepancias**. `.vscode` y `windows/flutter/ephemeral` no están presentes.
- Inventario reproducible del source y de los inputs de Inno (587 rutas con SHA-256): `D:\SuelosAR-HyperV-QA\Reports\Run-20261115-Differential-QA\source-snapshot-sha256.txt`; SHA-256 del inventario `17e1ec9fe35922a4322565b0c5ff9074b6c2afc41e9dcc82e496be97b0da5ce8`. Incluye los tres inputs Inno (script, icono y redistribuible Microsoft) verificados contra el repo.
- `flutter pub get --offline` en el snapshot: exit 0. Hash del lock antes y después: `8a851a7d033ac6d7d6aff05067002313094f0947b77c3e3411ba211d60bf0162` (idéntico).
- Build ejecutado desde el snapshot, sin `--no-build` ni configuración privada: `flutter build windows --release --no-pub --dart-define=SUelosAR_MAPLIBRE_NATIVE=true`. Exit 0, duración reportada por Flutter `1038,0 s`. Log: `D:\SuelosAR-HyperV-QA\Reports\Run-20261115-Differential-QA\build-transition-sanitized.log`.
- `suelosar.exe`: ProductVersion/FileVersion `1.8.1+26`, 897.536 bytes, SHA-256 `63b450519ebf74cf1935b0de3774c24bc8fdde66b0bebcbdad0a1bc74e924686`.
- `suelosar_update_helper.exe`: 96.256 bytes, SHA-256 `c9eae5bc8685ba6fd3222b7fcbcbb7918d4c31fcc86f3193998486dceacc71604`.
- Directorio Release: 436 archivos, 808.296.370 bytes.
- Advertencias de build: aviso deprecado CMake `FetchContent_Populate` del plugin MapLibre y linker warning `LNK4078` para `.voltbl`; el build devolvió exit 0. Flutter indicó `Nuget.exe not found, trying to download or use cached version`; no se cambió la instalación de NuGet.

### Setup completo 1.8.1+26

- ISCC 7 compiló el `SetupSuelosAR.iss` del snapshot con `SUELOSAR_VERSION=1.8.1+26`, `SUELOSAR_VERSION_INFO=1.8.1.26` y `SUELOSAR_BUILD_DIR` apuntando a ese Release. Exit 0; tiempo de Inno `119,687 s`. Log: `D:\SuelosAR-HyperV-QA\Reports\Run-20261115-Differential-QA\inno-transition-sanitized.log`.
- Setup: `D:\SuelosAR-HyperV-QA\BuildInputs\SuelosAR-1.8.1-26-sanitized-20261115-r2\artifacts\windows-installer\SuelosAR-Setup-1.8.1+26.exe`, 700.940.647 bytes, ProductVersion/FileVersion `1.8.1+26`, SHA-256 `ba46563db55ab42535db60e8910b435dea017338fbf0f8cb831664e63681dbe3`, Authenticode `NotSigned`.
- Sidecar SHA-256 creado junto al Setup; copia QA sin sobrescritura: `D:\SuelosAR-HyperV-QA\Installers\SuelosAR-Setup-1.8.1+26-sanitized-QA-20261115.exe`, con el mismo tamaño/hash. Hash del sidecar de esa copia: `1f330e6d17d514acefa56f9e9c80fc61c9973f3a307ba3f545cd1fd4d2fa717a`.
- La build/Setup usan solo el define público de renderer MapLibre. No incluyeron `.vscode/supabase.env.json`, claves privadas ni configuración copiada de `%TEMP%`.

### Intercambio con VM y estado observado

- Se volvió a verificar el SHA-256 del instalador público 1.8.0 antes de intentar transferirlo: `2149c392ffc3809e082730e0cc946c9ffd3c0c0661307cf4a4ae2450d77c882b`.
- `Copy-VMFile` falló con exit 1 y `0x800710DF` (“el dispositivo no está listo para su uso”). Guest Service Interface se habilitó solo durante el intento y se devolvió a su estado original deshabilitado. No se repitió el método.
- En la consola de VMConnect se observó una ventana de PowerShell Administrador con `irm https://get.activated.win | iex` y la interfaz “HWID Activation 3.14” en “Initializing”. No se ingresaron datos ni se interactuó con esos procesos. La instrucción del usuario prohíbe eludir licencias; por eso se detuvo toda interacción con el invitado y no se ejecutó ningún instalador ahí.
- El usuario confirmó ejecutar el Setup local no firmado en la VM, pero esa acción **no se realizó** debido al estado observado del invitado. No se instaló tampoco el baseline 1.8.0; no se verificó el manifiesto real de la instalación ni datos GIS/PDF/favoritos.

### Validación posterior

- Se añadió una prueba que verifica que un error de SHA en un archivo del ZIP elimina el staging parcial, y otra que verifica el inventario gestionado en disco mientras ignora cambios en archivos no administrados. La prueba diferencial cuenta con 4 casos y la de manifiesto con 7.
- `flutter test --no-pub test/services/windows_differential_update_test.dart test/services/windows_installation_manifest_test.dart test/services/windows_update_service_test.dart`: exit 0, **69 pruebas**.
- `dart analyze lib/services/windows_differential_update.dart lib/services/windows_installation_manifest.dart lib/services/windows_update_service_io.dart lib/services/windows_update_models.dart test/services/windows_differential_update_test.dart test/services/windows_installation_manifest_test.dart test/services/windows_update_service_test.dart`: exit 0, sin problemas.
- `dart format --set-exit-if-changed lib/services/windows_differential_update.dart test/services/windows_differential_update_test.dart`: exit 0, 0 archivos por formatear.
- `git diff --check`: exit 0.

El staging diferencial aún no está integrado al servicio de actualización y no existe el helper transaccional para aplicar/revertir deltas. El Setup 1.8.1+26 es un candidato de transición saneado, no un release candidato listo. La implementación y el QA de delta continúan pendientes.

`WINDOWS DIFFERENTIAL UPDATER NOT READY`
