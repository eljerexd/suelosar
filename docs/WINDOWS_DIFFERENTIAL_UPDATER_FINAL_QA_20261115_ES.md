# QA final del actualizador diferencial de Windows — 15/11/2026

## Veredicto

**WINDOWS DIFFERENTIAL UPDATER IMPLEMENTED — HYPER-V QA PARTIALLY BLOCKED**

El worker diferencial, el rollback explícito, la recuperación automática después de reiniciar y el fallback de Setup tuvieron validaciones reales en la VM. El Setup recuperó un archivo administrado faltante y el primer arranque actualizó el manifiesto a 1.8.2+27. No se completaron el flujo HTTP real desde la aplicación, UI/UAC, datos de usuario ni la inspección visual GIS; por eso el candidato todavía no está listo para publicación.

## Repositorio y protección

- Repositorio solicitado: `C:\Users\jerem\suelosar`.
- Rama: `main`; HEAD: `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`.
- El árbol ya contenía numerosos cambios staged/unstaged y archivos sin seguimiento de MapLibre, Córdoba, updater, pruebas y documentación. Se preservaron; no se cambió de rama ni se hizo reset, clean, commit, push, merge o publicación.
- Archivos de código modificados en esta continuación: `lib/services/windows_installation_manifest.dart` y `test/services/windows_installation_manifest_test.dart`. También se conservaron los cambios del trabajo diferencial ya en curso en `windows/runner/update_helper.cpp`, `test/services/windows_update_preview_controller_test.dart` y `test/widgets/windows_update_preview_test.dart`. Este informe es nuevo; no reemplaza los informes anteriores.
- La única VM usada fue `SuelosAR-Windows-QA`. Se preservaron sus checkpoints anteriores y se agregó antes de la prueba destructiva `SuelosAR-Windows-QA-PreSetupRecovery-20261115`, ID `60fc07c0-ee6c-45d4-accb-929d1f8f7b25`.
- La NIC de la VM continúa desconectada. Estado final: Windows en ejecución, SuelosAR cerrada, versión instalada `1.8.2+27`, C: con aproximadamente 65,73 GiB libres y D: con aproximadamente 315,24 GiB libres.
- No se instaló nada en el host ni se publicó ningún release.

## Corrección de manifiesto encontrada durante QA

El generador ejecutado en el arranque solo aceptaba la versión de transición 1.8.1. Una instalación reparada con Setup 1.8.2 conservaba el manifiesto viejo 1.8.1 y no obtenía el baseline necesario para futuras actualizaciones diferenciales.

Se amplió `WindowsInstallationManifestService.ensureTransitionBaseline()` para aceptar versiones estables desde 1.8.1, verificar que el build de `PackageInfo` sea numérico/coherente y regenerar atómicamente el inventario cuando versión/build no coinciden. Versiones anteriores a 1.8.1 siguen sin crear un baseline. Se agregó una regresión que migra un manifiesto 1.8.1+26 a 1.8.2+27, comprueba el inventario y conserva la validación de archivos.

La prueba focalizada de esa recuperación pasó: **1/1**, exit 0. La suite del servicio de manifiesto pasó: **8 pruebas**, exit 0. El primer intento con `--plain-name` sin citar el nombre compuesto fue interpretado por Flutter como rutas y salió 1; el comando corregido, con el argumento citado desde PowerShell, pasó.

## Candidato reconstruido

Se usó la instantánea de build ya aislada `C:\Users\jerem\AppData\Local\Temp\SuelosAR-DiffCandidate-182-27-20261115-r4`. Se copió a ella únicamente el servicio de manifiesto actualizado desde el checkout validado. SHA-256 de los archivos de identidad registrados en `BuildEvidence/source-files.json`:

| Archivo | SHA-256 |
|---|---|
| `lib/services/windows_installation_manifest.dart` | `55c7a2917757f8de34df996f37350d7d74b0ff01da7464fcd05d6757ad415076` |
| `windows/runner/update_helper.cpp` | `e6ee79ea198b6ca650edac199a19082fc7e95fd2fea3d7dcd86a23dbe521c1e5` |
| `pubspec.yaml` | `ef2a4c39e0e4653b06a8e03c59b41a17e292fbd591a985f4d0aa024ffd3e378c` |

La aplicación del candidato informa `ProductVersion=1.8.2+27`, SHA-256 `9a18007876290b8ddee51d097ef9aca3a5e60476339c3bc93ce95cf02afda990`; el helper SHA-256 `6ede87638b57b018266acfc7d00edd8f26d381bba4cad97b6689561adfb99796`. El Release contiene 436 archivos y 808.765.374 bytes.

| Artefacto | Tamaño | SHA-256 | Verificación |
|---|---:|---|---|
| Setup `SuelosAR-Setup-1.8.2+27.exe` | 701.098.702 bytes | `618accef2d29660215cbac822f98274cea29a1cdee64a0a2e19fb7a2c6f6d7af` | ProductVersion 1.8.2+27; sidecar coincide |
| ZIP `SuelosAR-Differential-1.8.2+27-win-x64-maplibre-native.zip` | 9.145.580 bytes | `35c96d377c728d32319784cc833ea4c691cdb254816586281d21b407051b2973` | sidecar coincide |
| Manifiesto diferencial | 112.062 bytes | `972aa01a9f3ba52089f0437856e13542824b127636b9168c298941d7116a8f35` | sidecar coincide |

El paquete declara baseline mínimo 1.8.1+26: 11 archivos modificados, 421 sin cambios, ninguno agregado o removido. El ZIP equivale a cerca de 1,3 % del tamaño del Setup. Es comparación de tamaños de artefactos, **no** bytes medidos por HTTP. Los artefactos y logs están en `D:\SuelosAR-HyperV-QA\Candidates\1.8.2+27-fullsetup-recovery-baseline-20261115\`.

Comandos de build y resultados:

| Comando | Resultado |
|---|---|
| `flutter build windows --release --no-pub --build-name=1.8.2 --build-number=27 --dart-define=SUelosAR_MAPLIBRE_NATIVE=true` | exit 0; 80,6 s. Advertencias MSB8029 por usar la instantánea en Temp; build completado. Log `BuildEvidence/flutter-build-windows.log`. |
| `dart --packages=.dart_tool/package_config.json tool/build_windows_differential_package.dart --baseline-manifest=<candidato>\baseline-installation-manifest.json --target-dir=<candidato>\Release --output-dir=<candidato>\Differential-Package --version=1.8.2+27 --renderer=maplibre-native` | exit 0; 11 modificados, 421 iguales; log `BuildEvidence/differential-package-retry.log`. |
| `powershell -NoProfile -ExecutionPolicy Bypass -File <snapshot>\tool\build_windows_installer.ps1 -IsccPath 'C:\Program Files\Inno Setup 7\ISCC.exe' -OutputDir <candidato>\FullSetup-Validated -BuildDir <snapshot>\build\windows\x64\runner\Release` | exit 0; compilación Inno Setup 79,375 s; log `BuildEvidence/inno-setup-build.log`. |

El primer llamado al builder diferencial usó un directorio que el propio comando ya había creado y el builder salió 255 sin sobrescribirlo; se conservó ese directorio vacío y se repitió con `Differential-Package`, que terminó con exit 0. La primera copia PowerShell Direct no encontró el directorio destino remoto; se creó el directorio de QA y la transferencia verificada se completó. Un primer `Checkpoint-VM` incluyó un parámetro `-Description` no soportado; el checkpoint se creó después con los parámetros válidos.

## Fallback de Setup en Hyper-V

Antes de instalar se verificaron el manifiesto 1.8.1+26 (`0185d3f0a227aa20dcc9853e9a3ee69839a0b969c346d664da4b5f9e0ae7480d`) y los **432/432** archivos administrados del baseline. Se guardó fuera de `Program Files` una copia del `app_links_plugin.dll` original y luego se quitó ese archivo de la instalación como falla controlada.

Setup fue transferido por PowerShell Direct y su SHA-256 en el huésped coincidió con `618accef...d7af`. Comando ejecutado en el invitado:

```powershell
SuelosAR-Setup-1.8.2+27.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /LOG=<evidencia-guest>\inno-setup.log
```

Exit code **0**, ruta `C:\Program Files\SuelosAR`. Instaló 1.8.2+27 y restauró el DLL faltante con SHA-256 `0ca7e27d759fb242d3a25134b80d68fd9c634b7ea4363f5e0313cd10b083905d`. Se compararon los 436 archivos del Release contra los archivos instalados: **0 faltantes, 0 hashes/tamaños distintos**. Los dos archivos extra, `unins000.exe` y `unins000.dat`, son metadatos del instalador.

El primer arranque desde PowerShell Direct creó el manifiesto para `1.8.2`, build `27`, con 432 archivos administrados, 0 discrepancias y SHA-256 `541725d937460172229b9083ae8de6e931244118dca64bbc44e9aacd26e6f078`. Así queda verificada la regeneración real de baseline después de Setup. El proceso permaneció abierto 80 segundos y no expuso `MainWindowHandle`; se cerró únicamente el proceso de prueba iniciado por esta validación. No se capturó pantalla ni se considera esto una validación visual.

Evidencia: `HyperV-Evidence\SetupRecovery-20261115\`, incluyendo log Inno, Setup transferido, copia previa del DLL, manifiesto resultante y comparación de Release instalado.

## Recovery por reinicio y actualización/rollback diferencial

Se conserva la prueba previa de reinicio forzado y recuperación automática: después de una interrupción inyectada tras reemplazar el primer archivo, la VM reinició y el mecanismo `ONSTART` bajo SYSTEM revirtió la transacción. El resultado previo volvió a verificar los 432 archivos de baseline, versión 1.8.1+26 y el manifiesto original; la tarea temporal de recovery se eliminó. Los detalles crudos permanecen en `D:\SuelosAR-HyperV-QA\Candidates\1.8.2+27-restart-recovery-20261115\HyperV-Evidence\RestartRecovery-20261115\`.

También se preservan los resultados anteriores de aplicación worker 1.8.1+26 → 1.8.2+27 y rollback explícito, ambos exit 0, con verificación completa del inventario. El diff C++ de recuperación usa Task Scheduler y Job Object para acotar la espera; compila con `/W4 /WX`. El fault injection solo se activa mediante la variable de QA y queda excluido del build de producción.

## Tests y validación local

La única ejecución completa disponible fue `flutter test --no-pub`, 15/11/2026 21:41:49–21:42:52 -03, 62,13 s, exit **1**, sin timeout: **541 passed, 7 failed, 1 skipped**. Log completo: `D:\SuelosAR-HyperV-QA\Candidates\1.8.2+27-restart-recovery-20261115\BuildEvidence\full-flutter-test-suite.log`; metadata a su lado. No se repitió la suite completa.

Fallos de esa ejecución, previos a los arreglos focalizados que se validaron después:

1. `test/services/windows_update_preview_controller_test.dart`: `preview state is volatile and cannot run a real update check` — intentaba usar el preview sin `SUelosAR_UPDATE_PREVIEW=true`.
2. `test/services/windows_update_service_test.dart`: `WindowsUpdateService Inno output name and updater selector share the pubspec version` — detector estático aún encontraba `TerminateProcess(` en el helper.
3. `test/widgets/windows_update_preview_test.dart`: `update indicator opens the preview and Más tarde closes it`.
4. `test/widgets/windows_update_preview_test.dart`: `Descargar closes the dialog and starts popup progress`.
5. `test/widgets/windows_update_preview_test.dart`: `popup cancellation returns to a dismissible cancelled state`.
6. `test/widgets/windows_update_preview_test.dart`: `simulation completes at 100 percent without a real callback`.
7. `test/widgets/windows_update_preview_test.dart`: `centered update dialog remains usable in a narrow window`.

La prueba Home `Home launcher opens and filters soil memories` completó dentro de esa suite; el log llega a +541 y no la lista entre fallos. Los cambios posteriores condicionan los previews a su modo compile-time, conservan una prueba de que el factory queda deshabilitado por defecto, y reemplazan el cierre global `TerminateProcess` del supervisor por Job Object.

Validación focal posterior:

| Comando | Resultado |
|---|---|
| `flutter test --no-pub test/services/windows_update_preview_controller_test.dart` | exit 0; 1 passed, 1 skipped. |
| `flutter test --no-pub test/widgets/windows_update_preview_test.dart` | exit 0; 5 passed, 5 skipped. |
| Los dos comandos anteriores con `--dart-define=SUelosAR_UPDATE_PREVIEW=true` | exit 0; controller 1 passed/1 skipped; widgets 10 passed. |
| `flutter test --no-pub test/services/windows_differential_update_test.dart test/services/windows_installation_manifest_test.dart test/services/windows_update_service_test.dart` | exit 0; 75 passed. Log `BuildEvidence/final-focused-validation/updater-core-tests.log`. |
| `flutter test --no-pub test/services/windows_update_indicator_controller_test.dart test/windows_update_status_indicator_test.dart test/services/windows_update_success_confirmation_test.dart test/widgets/windows_update_success_dialog_test.dart test/windows_build_configuration_test.dart` | exit 0; 56 passed. Log `BuildEvidence/final-focused-validation/updater-ui-config-tests.log`. |
| `dart analyze <9 archivos de servicios y pruebas del updater/manifiesto>` | exit 0; `No issues found!`. Log `BuildEvidence/post-suite-focused/focused-analysis.log`. |
| `dart format --set-exit-if-changed lib/services/windows_installation_manifest.dart test/services/windows_installation_manifest_test.dart` | exit 0; 0 archivos cambiados. |
| `git diff --check` | exit 0. |

En la validación se preservaron además intentos de diagnóstico con argumentos/rutas incorrectos: un análisis apuntó a un controller `.dart` que no existe y salió 1; se corrigió a los archivos reales y `dart analyze` pasó. No son validaciones exitosas ni se contaron como tales.

## Pendientes que bloquean una aprobación completa

- **HTTP real y bytes:** no se habilitó red ni se ejecutó servidor HTTP en la VM. El NIC sigue desconectado. El tamaño de ZIP no representa bytes recibidos por el cliente. Falta ejecutar la ruta de descubrimiento manifiesto, descarga streaming, contador, Content-Length, SHA, extracción/staging y worker a través del HTTP client real.
- **UI/UAC:** no se probó el flujo normal de usuario para consultar, descargar, cancelar, cerrar app, invocar broker, confirmar UAC y reiniciar la app. PowerShell Direct permitió el Setup silencioso; no sustituye la sesión UI/UAC.
- **Datos de usuario:** no se encontraron favoritos ni preferencias de QA sembrados y no se fabricaron. Su preservación real sigue sin probarse.
- **GIS y PDF visual:** no se pudieron revisar MapLibre, provincias, polígonos, límites, etiquetas, PMTiles, PDFs, catálogo ni regresión de labels por screenshot. La VM permaneció sin mecanismo visual usado en esta tarea.
- **Suite completa:** la ejecución única termina con 7 errores; los focused checks posteriores cubren los tests corregidos, pero la suite completa no se repitió por el límite de una ejecución.
- **Otros escenarios:** no se hicieron en VM los casos de descarga interrumpida, ZIP corrupto, eliminación declarada, updates sucesivos, modo offline/online desde UI ni UAC cancelado.

No se afirma que el updater esté listo para una release pública. La recuperación automática tras reinicio y el Setup de reparación sí quedaron validados; los controles visuales, HTTP/UI y persistencia de datos aún necesitan pruebas específicas.
