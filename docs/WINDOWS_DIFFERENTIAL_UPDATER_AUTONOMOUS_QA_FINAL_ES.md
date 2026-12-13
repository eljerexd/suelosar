# SuelosAR — Diagnóstico y preparación del actualizador diferencial

**Fecha:** 17 de noviembre de 2026
**Resultado:** `NOT COMPLETED — EXTERNAL BLOCKER DOCUMENTED`

## Estado verificado

- Repositorio: `C:\Users\jerem\suelosar`, rama `main`, HEAD `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`.
- VM: `SuelosAR-Windows-QA`, encendida. No se cambió de checkpoint ni se eliminó ninguno.
- La instalación de QA está en `1.8.1+26`; SuelosAR y `suelosar_update_helper.exe` están cerrados.
- El servidor de staging sigue ejecutándose dentro de la VM en `https://127.0.0.1:38443`.
- No se ejecutó el worker ni se inició una actualización. No se publicaron assets ni se modificó el historial Git.

El árbol de trabajo ya tenía modificaciones y archivos sin seguimiento de Córdoba, MapLibre, updater y documentación. Se conservaron. Este trabajo añadió el diagnóstico indicado abajo y este informe.

## Qué demuestra la evidencia de la falla previa

La primera aplicación diferencial llegó al worker. El manifiesto usado al generar aquel paquete y el baseline declarado por el paquete coincidían (`78338E…F72420B7`). El worker alcanzó a sustituir 7 archivos de 13, falló aplicando el siguiente y luego falló el rollback. Los logs preservados solo registraban `file_apply_failed` y `rollback_failed`; no guardaban archivo, API de Windows, etapa ni código Win32. Por eso **la llamada exacta que falló en aquel intento no puede reconstruirse**.

El mensaje posterior «El baseline cambió antes de aplicar…» apareció después de que la instalación quedara parcialmente modificada. En ese estado, el rechazo de integridad era correcto: no se debe debilitar esa validación.

Durante la reinstalación QA también se encontró otra discrepancia, separada de la falla inicial: el Setup reemplazó archivos manteniendo la misma versión/build y el manifiesto local anterior quedó obsoleto. Ese manifiesto (`0614A87F…3C465E`) tenía 11 diferencias administradas. Se preservó, se regeneró el manifiesto mediante el inicio normal de la aplicación y se verificó el nuevo inventario: 437 archivos administrados, cero diferencias. La regeneración dejó el baseline actual en `DE438CC332A22B03EFD43EA95627A0BE48386535D70467D98C9BFA8DC39E0119`.

No se cambió la política de archivos administrados ni se omitieron hashes. El problema de refresco del manifiesto durante una reinstalación con la misma versión queda como riesgo independiente; esta sesión lo resolvió para la VM QA y no afirma haberlo corregido en producción.

## Cambio limitado del worker

Se modificó `windows/runner/update_helper.cpp` para que el próximo intento pueda identificar el fallo real:

- `CopyFileAtomicVerified` ahora registra si falló al retirar un temporal, copiar, verificar el hash o reemplazar el destino, junto con el error Win32 y los hashes disponibles.
- El ciclo de rollback registra la ruta que falla y continúa intentando restaurar las demás entradas seguras. Solo declara rollback completo después de verificar toda la instalación y restaurar correctamente el manifiesto.
- Las comprobaciones de baseline, hashes y rutas seguras permanecen activas.

El archivo anterior a esta instrumentación se conserva en `D:\SuelosAR-HyperV-QA\AutonomousQA-Recovery-20261117-1429\source\update_helper.cpp.before-diagnostics` (SHA-256 `E6EE79EA198B6CA650EDAC199A19082FC7E95FD2FEA3D7DCD86A23DBE521C1E5`). El archivo actual tiene SHA-256 `C797D85B511042C7662E7A17C9359EFB3FD0C11CF605FF0C27563DA44C1E3BAB`.

La instrumentación compiló, pero no fue ejercitada por una nueva aplicación diferencial. Por lo tanto no se conoce todavía la causa Win32 original ni se puede afirmar que el worker o el rollback ya hayan pasado una prueba real.

## Candidato origen y baseline real

Se compiló e instaló en la VM un Setup QA identificado como tal:

- Setup: `D:\SuelosAR-HyperV-QA\Candidates\1.8.1+26-Differential-Worker-Diagnostics-QA-20261117-1501\PublicationAssets-QA\SuelosAR-Setup-1.8.1+26.exe`
- SHA-256: `9C4D30EF58197EAB20387A609624B979355550A936AE891C81AD9AD755EF7855`
- Ejecutable instalado `suelosar.exe`: `62BDB976F952F3B02573F4EAC1802FBB9FF0F6A47A7D39D79B0CFEC2857FDFC5`, versión `1.8.1+26`.
- `data/app.so`: `F5C8BA5682D5352E64A54C708BC1656FDCEC1CCA3A1B76D031793B1302078433`.
- Helper instalado: `6E05BEE8A377DBD093AC3DA2EEB36F8537E3E91085BB4004910AE02DFECF6258`.
- Manifiesto instalado usado para el paquete: `DE438CC332A22B03EFD43EA95627A0BE48386535D70467D98C9BFA8DC39E0119`.

El comando Flutter se ejecutó con `--build-name=1.8.1 --build-number=26`, `SUelosAR_UPDATE_STAGING_BASE=https://127.0.0.1:38443` y `SUelosAR_UPDATE_REQUIRE_DIFFERENTIAL=true`. El archivo `app.so` contiene el endpoint local y los símbolos de la ruta de manifiesto diferencial. La configuración global de Flutter se restauró exactamente (SHA anterior y posterior `CA3D163BAB055381827226140568F3BEF7EAAC187CEBD76878E0B63E9E442356`). Un primer Setup mal rotulado por el script como `1.8.2+27` se conservó, no se instaló y no se usó; el Setup QA correcto se generó después con Inno Setup y su ProductVersion fue verificado.

## Destino y paquete regenerados

El bundle destino `1.8.2+27` se construyó desde el código actual en un directorio de build aislado. El manifiesto de build registra el baseline exacto de la VM (`DE438…E0119`, versión mínima `1.8.1+26`). La comparación produjo 10 archivos modificados, 0 agregados, 0 eliminados y 427 sin cambios.

- Bundle: `D:\SuelosAR-HyperV-QA\Candidates\1.8.2+27-Differential-Target-QA-20261117\Bundle`
- Ejecutable: `38351B1EE92DDD56B23CC1E18619036577F15BE01B5BEB5C611A845A01F3AC01`, versión `1.8.2+27`.
- Helper destino: `023B2FA007F425C3D1DA5D33F1109403C474EF064B5589D857221DC09E26BC71`.
- ZIP: `SuelosAR-Differential-1.8.2+27-win-x64-maplibre-native.zip`, 3.742.078 bytes, SHA-256 `7C12E1E291657CF088C25DF04944CD1CF0674AAABD2795C213A1DF52AC3B5973`.
- Manifiesto remoto: 113.103 bytes, SHA-256 `8086E97DC90DD54EE700B3AEC3D5179AFDBBACD1C8C718C08E028588DB40B283`.
- `build-manifest.json`: SHA-256 `F3C94346F39D1176B8F4C96880271221089D39CB2F673D0C5FFF0106612A6B25`.

El preflight verificó las 10 entradas ZIP contra tamaño y SHA-256 del manifiesto: 10 coincidencias, cero discrepancias. Los artefactos anteriores y el staging que estaba instalado antes de esta preparación se conservaron. La copia del staging anterior está en `D:\SuelosAR-HyperV-QA\AutonomousQA-Recovery-20261117-1429\staging-before-refresh-20261117-154826`.

## Staging HTTPS en la VM

Se reemplazaron los seis archivos de staging después de detener únicamente la tarea del servidor; luego se reinició esa tarea. Los hashes del staging del guest coinciden con `Staging-Ready`.

Desde PowerShell Direct en el guest, sin omitir validación TLS, se descargaron y verificaron:

| Solicitud | HTTP | Bytes | SHA-256 |
|---|---:|---:|---|
| `GET /repos/eljerexd/Web-SuelosAR/releases/latest` | 200 | 5.283 | `082E6F730649FE4B5161C23EF05C323607BA7618137F02CA051AF655236D6A5A` |
| Manifiesto diferencial | 200 | 113.103 | `8086E97DC90DD54EE700B3AEC3D5179AFDBBACD1C8C718C08E028588DB40B283` |
| Sidecar del manifiesto | 200 | 135 | `7057C6BCDDB25FEE99123390040E2AB85A714CBB1F8CAC2A1BEA119198326C49` |
| ZIP diferencial | 200 | 3.742.078 | `7C12E1E291657CF088C25DF04944CD1CF0674AAABD2795C213A1DF52AC3B5973` |
| Sidecar del ZIP | 200 | 125 | `5B685EE9014422D57AF5E40C6EFAC2E2FC3D58D36353363500DCF876C2EDEBEB` |
| Sidecar del Setup | 200 | 94 | `A7A07411F2A4EF8BB7383C7014B33D8D7471CE0AA2948ED5C4391C0040EA7566` |
| Ejecutable Setup completo | 410 | 0 | No servido intencionalmente |

El tag recibido fue `v1.8.2+27`; el manifiesto destino declara versión `1.8.2+27`, plataforma Windows x64 y renderer `maplibre-native`. El sidecar del Setup anuncia el hash `B5291BB4317F5FA4FD45396D59DBF13DE22FE32F68EC4D7057A7E4B877454E19`, pero el ejecutable no está disponible en staging: el cliente QA tiene `SUelosAR_UPDATE_REQUIRE_DIFFERENTIAL=true` para impedir el fallback al Setup.

**Límite de esta prueba:** esas solicitudes HTTP fueron hechas por PowerShell Direct, no por la aplicación. Demuestran que staging entrega exactamente los artefactos y que el TLS del guest los acepta. No demuestran por sí solas que la UI de SuelosAR haya consultado el release, seleccionado el ZIP o arrancado el worker.

## Validaciones ejecutadas

| Comando | Resultado |
|---|---|
| `MSBuild.exe build\windows\x64\runner\suelosar_update_helper.vcxproj /t:Build /p:Configuration=Release /p:Platform=x64 /p:BuildProjectReferences=false /v:minimal` | Exit 0; compilación C++ registrada en `AutonomousQA-Recovery-20261117-1429\helper-build\msbuild-release.log`. |
| 9 tests focalizados de updater/UI, incluidos ZIP, manifiestos, selección diferencial y estados | 59/59, exit 0; `...\1.8.1+26-Differential-Worker-Diagnostics-QA-20261117-1501\Evidence\focused-tests.log`. |
| Tests de staging y diferencial con defines QA | 8/8, exit 0; `...\1.8.2+27-Differential-Target-QA-20261117\Evidence\staging-client-test-with-defines.log`. |
| `flutter test --no-pub test/services/windows_update_service_test.dart` | 64/64, exit 0; `...\Evidence\windows-update-service-tests-20261117-155729.log`. |
| `flutter analyze --no-pub` | Exit 0, sin issues; `...\Evidence\flutter-analyze.log`. |
| `dart format --output=none --set-exit-if-changed <15 archivos Dart del updater>` | Exit 0, ningún archivo para reformatear; `...\Evidence\dart-format-check.log`. |
| `git diff --check` | Exit 0; confirmado nuevamente al cierre. |

Se preservaron dos ejecuciones de test mal configuradas, sin ocultarlas: una lanzada desde `C:\Users\jerem\.codex\worktrees\5f76\suelosar` (no es el checkout; exit 1 porque allí no está `flutter_test`) y otra que aplicó los defines de staging a todos los tests mockeados de `windows_update_service_test.dart` (40 pasaron, 31 fallaron porque esos fixtures no usan el endpoint local). La repetición válida del servicio sin esos defines pasó 64/64; los tests de staging se ejecutaron aparte con los defines QA y pasaron 8/8.

La primera validación HTTP también tuvo un error en el script local (`Get-FileHash -InputObject` no está disponible en el PowerShell del guest) y una comprobación posterior interpretó incorrectamente objetos de PowerShell Remoting. Se corrigió la lectura, se descargaron nuevamente los artefactos y sus hashes y códigos HTTP quedaron registrados. Una consulta directa posterior confirmó la tarea `Running` y cero procesos SuelosAR/helper.

## Bloqueo para completar el end-to-end

El helper ejecuta `ShellExecuteExW` con el verbo `runas`; la aplicación real necesita presentar el consentimiento UAC del guest para invocar el worker elevado. Esta sesión de PowerShell Direct no es un escritorio interactivo y no se automatizó ni se aceptó el consentimiento. Tampoco se usó VMConnect/Computer Use, no se pulsó Actualizar y no se ejecutó el worker manualmente.

Por eso siguen pendientes la detección observada desde la UI, la descarga iniciada por la app, la ejecución elevada, la aplicación/rollback real, el estado `committed`, el reinicio a `1.8.2+27` y la verificación GIS. El siguiente paso seguro es que una persona abra la VM, confirme en la UI que aparece una actualización diferencial, inicie la descarga y acepte el UAC. Si vuelve a fallar, los logs nuevos deben indicar archivo, etapa, Win32 y hash para continuar el diagnóstico. No usar el Setup completo en este staging.

## Limpieza temporal solicitada

La única ruta autorizada para borrar era `C:\Users\jerem\suelosar\.widget_preview`. Se verificó que es un directorio real de preview UI (71 archivos, 30 directorios, 25.706.854 bytes), sin reparse points, tareas programadas ni procesos externos en uso. La herramienta de ejecución rechazó `Remove-Item -LiteralPath ... -Recurse -Force` con `blocked by policy`; no se intentó eludir esa revisión. **La carpeta sigue presente**, por lo que la limpieza pedida no quedó completa. No se borraron informes, logs, checkpoints, candidatos, paquetes ni evidencia.

## Archivos y artefactos

- Cambio de fuente propio: `windows/runner/update_helper.cpp` (diagnóstico detallado y rollback que intenta todas las entradas seguras).
- Informe nuevo: este archivo.
- Evidencia de builds, tests y staging: `D:\SuelosAR-HyperV-QA\Candidates\1.8.1+26-Differential-Worker-Diagnostics-QA-20261117-1501\Evidence\` y `D:\SuelosAR-HyperV-QA\Candidates\1.8.2+27-Differential-Target-QA-20261117\Evidence\`.
- No se modificaron Android, el repo de distribución ni ramas. No se hicieron commits, push, tags ni publicaciones.

## Veredicto

`NOT COMPLETED — EXTERNAL BLOCKER DOCUMENTED`
