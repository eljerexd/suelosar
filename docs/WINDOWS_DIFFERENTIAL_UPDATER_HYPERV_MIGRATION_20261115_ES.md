# QA Hyper-V por PowerShell Direct — migración 1.8.0 a 1.8.1+26

## Resultado de esta continuación

Se completó en la VM QA la instalación real del release público 1.8.0, su actualización in-place al candidato 1.8.1+26 y la generación y verificación independiente del manifiesto instalado. La VM quedó preservada con el checkpoint posterior a la migración. El motor diferencial de producción todavía no está integrado ni probado; por eso esta evidencia no demuestra una actualización diferencial.

## Repositorio y preservación

- Repositorio: `C:\Users\jerem\suelosar`.
- Rama: `main`; HEAD: `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`.
- Se verificó `git status --short --branch`; los cambios y archivos sin seguimiento preexistentes se conservaron. No se modificó código fuente durante esta continuación.
- No hubo cambio de rama, reset, clean, commit, push, merge, publicación ni instalación en el host.
- Archivos nuevos de esta etapa: este informe. La evidencia operativa está en `D:\SuelosAR-HyperV-QA\Reports\Run-20261115-PowerShellDirect-Migration\`.

## Acceso al invitado y activación

Se usó `Import-Clixml` bajo la cuenta host `JEREPC\jerem` y una sesión PowerShell Direct persistente a `SuelosAR-Windows-QA`. La contraseña no se mostró ni se guardó en logs. El invitado respondió como `DESKTOP-B15UD9M\SuelosARQA`, con permisos de administrador. El SO es Windows 11 Pro, build 26200, con 68,77 GB libres antes de instalar.

La consulta de solo lectura `slmgr.vbs /xpr` indicó activación permanente. La salida filtrada de `/dlv` indicó `License Status: Licensed` y canal `Retail`. No se ejecutaron acciones de activación ni se modificó la licencia.

El adaptador de red de la VM permaneció desconectado; no se alteró la red del host ni la configuración global de Hyper-V.

## Artefactos y transferencia

| Artefacto | Tamaño | SHA-256 verificado dentro del invitado |
|---|---:|---|
| Setup público 1.8.0 | 700.936.729 bytes | `2149c392ffc3809e082730e0cc946c9ffd3c0c0661307cf4a4ae2450d77c882b` |
| Setup QA 1.8.1+26 | 700.940.647 bytes | `ba46563db55ab42535db60e8910b435dea017338fbf0f8cb831664e63681dbe3` |

Cada hash dentro del invitado coincidió con el contenido de su sidecar `.sha256`. Los instaladores se copiaron con `Copy-Item -ToSession` al directorio nuevo `C:\SuelosAR-QA\Installers\Migration-20261115-1800`; la transferencia duró 136,21 s para 1.8.0 y 164,84 s para 1.8.1+26. No se sobrescribió ningún archivo preexistente.

El ISO QA continúa conectado en SCSI 0:1. Se preservaron el ISO, el VHDX vacío del intento anterior, el directorio temporal del generador y todos los checkpoints existentes.

## Instalación base y transición

Los dos Setup se ejecutaron exclusivamente dentro del invitado con `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-` y log de Inno Setup independiente.

| Etapa | Inicio UTC | Fin UTC | Duración | Salida |
|---|---|---|---:|---:|
| Instalación limpia 1.8.0 | 2026-11-15 21:06:19Z | 2026-11-15 21:08:26Z | 127,30 s | 0 |
| Upgrade 1.8.0 → 1.8.1+26 | 2026-11-15 21:13:38Z | 2026-11-15 21:15:10Z | 92,05 s | 0 |

El baseline registró `SuelosAR 1.8.0`, `ProductVersion 1.8.0+25` y destino `C:\Program Files\SuelosAR`. Después del upgrade, Windows registró `SuelosAR 1.8.1+26`, `ProductVersion 1.8.1+26` y el mismo destino. La clave de desinstalación resultante es `{C7098677-ADDE-4FE4-A0FA-E24AC63B3CD0}_is1`, consistente con el `AppId` del Setup actual. El log de transición informa que Inno Setup reutilizó `unins000.dat` y encontró la instalación previa en el mismo destino.

El ejecutable y el plugin nativo `maplibre_native_plugin.dll` se instalaron. Se encontraron seis archivos PMTiles, con 630.313.330 bytes en total. Estos inventarios demuestran la presencia de recursos, no la apertura visual de mapas.

## Manifiesto instalado

El primer inicio del ejecutable `C:\Program Files\SuelosAR\suelosar.exe` generó el manifiesto en:

`C:\Users\SuelosARQA\AppData\Local\SuelosAR\Manifests\installation-manifest.json`

El manifiesto declara schema 1, versión `1.8.1`, build `26`, plataforma `windows-x64`, renderer `maplibre-native` y 436 entradas: 432 administradas y 4 no administradas. Su SHA-256 es `0185d3f0a227aa20dcc9853e9a3ee69839a0b969c346d664da4b5f9e0ae7480d`.

La validación independiente contra `C:\Program Files\SuelosAR` recalculó hashes y tamaños de todas las entradas:

- 436 de 436 archivos verificados, 808.296.370 bytes.
- Cero errores de tamaño o SHA-256.
- Cero archivos instalados omitidos o rutas del manifiesto ausentes.
- Cero puntos de reanálisis detectados.
- Ninguna ruta del manifiesto apunta a `Users`, `AppData`, favoritos, ajustes o logs.

El manifiesto, el resultado JSON de validación y ambos logs de Setup se copiaron a la carpeta de evidencia indicada arriba. Los logs de instalación conservan el estado completo del Setup.

## Ejecución y límites de la comprobación visual

Se inició el ejecutable instalado mediante PowerShell Direct para activar la creación del manifiesto. El proceso respondió y cargó `flutter_windows.dll` y `maplibre_native_plugin.dll`. Como se inició desde WinRM, su `MainWindowHandle` fue 0: esto no prueba que se haya mostrado una ventana ni valida renderizado visual. Luego se cerró únicamente el proceso que se había iniciado para esta comprobación.

La instalación de baseline comenzó en un perfil donde no existían directorios de datos SuelosAR conocidos. No se crearon favoritos ni se cambiaron ajustes dentro de la aplicación. Por tanto, no se validó conservación real de favoritos/ajustes. Tampoco se abrió GIS, PDFs o catálogo, ni se verificaron polígonos, límites, etiquetas o funcionamiento offline en pantalla.

Se guardó el estado migrado con el checkpoint `SuelosAR-Windows-QA-Validated-1.8.1+26-20261115`, ID `2f99fd8c-f60b-4788-a7ad-ea70932c4511`, creado el 15/11/2026 a las 18:25:36 local. También siguen presentes los checkpoints Baseline, PreUpdater-Test y PreMigration-Activated; ninguno fue restaurado ni eliminado. La VM queda `Running`, con la red desconectada y el instalador de QA aún conectado.

## Validación local

- `flutter test --no-pub test/services/windows_differential_update_test.dart test/services/windows_installation_manifest_test.dart test/services/windows_update_service_test.dart`: exit 0, **71 pruebas pasaron**, inicio 18:28:40 y fin 18:29:13 local. Log: `focused-tests.log`.
- `dart analyze` sobre los cinco servicios/modelos y dos archivos de prueba del actualizador: exit 0, `No issues found!`. Log: `focused-analyze.log`.
- `dart format --set-exit-if-changed` sobre los mismos siete archivos: exit 0, cero archivos cambiados. Log: `focused-format.log`.
- `git diff --check`: exit 0. Log: `git-diff-check.log`.

Los comandos exactos, resultados, logs, manifiesto y hashes de evidencia se conservan en `D:\SuelosAR-HyperV-QA\Reports\Run-20261115-PowerShellDirect-Migration\`.

## Trabajo diferencial aún pendiente

El código actual valida manifests y prepara staging/`apply.tsv`/`remove.txt`, pero la ruta de producción aún no descubre ni descarga el manifiesto diferencial desde GitHub ni integra el paquete al servicio/controlador. El auxiliar actual gestiona el Setup completo; no aplica paquetes diferenciales con elevación, journal transaccional y rollback. Tampoco hay un artefacto 1.8.2 diferencial preparado en este run.

Por eso no se probaron checksum/package fallido mediante la ruta real, cancelación, aplicación interrumpida, rollback, recuperación con Setup, actualización con la app abierta, bytes descargados diferenciales, preservación de datos sembrados ni una actualización real 1.8.1 → 1.8.2. Estas faltas son trabajo de implementación; no se atribuyen a un bloqueo de PowerShell Direct.

## Veredicto

`WINDOWS DIFFERENTIAL UPDATER NOT READY`

## Comprobación final del invitado

El 15/11/2026 a las 18:37:47 (-03:00), se volvió a importar la credencial guardada con `Import-Clixml` y se abrió una sesión PowerShell Direct de solo lectura. No se imprimió ni registró la contraseña. Se confirmó:

- VM `SuelosAR-Windows-QA`: `Running`, funcionamiento normal.
- Invitado `DESKTOP-B15UD9M`, identidad `DESKTOP-B15UD9M\SuelosARQA`, administrador local.
- `C:\Program Files\SuelosAR\suelosar.exe`: presente, `ProductVersion=1.8.1+26`.
- Manifiesto presente en `%LOCALAPPDATA%\SuelosAR\Manifests\installation-manifest.json`: versión `1.8.1`, build `26`, 436 entradas.
- Adaptador de red del invitado: `Disconnected`; disco C: con 66,68 GiB libres.
- Continúan presentes los cuatro checkpoints enumerados arriba, incluido `SuelosAR-Windows-QA-Validated-1.8.1+26-20261115`. No se restauró ni eliminó ninguno.

Esta lectura confirma persistencia de la instalación y del manifiesto después del checkpoint. No añade validación visual de GIS, PDF o catálogo.

La brecha productiva también se confirmó en el código actual: `checkForUpdates()` (`lib/services/windows_update_service_io.dart:82`) solo busca el Setup; `downloadUpdate()` (`:260`, especialmente `:291-332`) consume `check.installer` y el handoff `launchInstaller()` (`:549`) invoca el flujo Inno Setup. `WindowsDifferentialPackageStager.stage()` (`lib/services/windows_differential_update.dart:269`) solo prepara archivos/listas; `windows/runner/update_helper.cpp:475-533` recibe y valida argumentos de Setup y luego informa `READY` para iniciar ese instalador. No hay protocolo productivo para delta, aplicación transaccional, journal ni rollback. En consecuencia, el candidato diferencial no se activó ni se simuló con archivos ficticios.
