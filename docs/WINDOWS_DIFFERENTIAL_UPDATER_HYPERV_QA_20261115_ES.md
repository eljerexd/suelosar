# Actualizador diferencial de Windows — implementación y QA Hyper-V

## Estado y conclusión

Se integró y probó una actualización diferencial real en la VM desde `1.8.1+26` a un candidato local `1.8.2+27`, y se verificó una reversión completa al baseline. El helper detectó y rechazó una primera ejecución mientras SuelosAR seguía abierto. Se generaron Setup, paquete diferencial, manifiesto remoto, metadatos de compatibilidad, build manifest y checksums.

El resultado **no alcanza la aceptación completa**: la ruta real de descubrimiento/descarga HTTP no se ejecutó en Windows, no se probaron recuperación automática tras reinicio ni la ruta de elevación/UAC del broker, el Setup 1.8.2 no se instaló en la VM y no hubo inspección visual GIS/PDF/catálogo ni datos de usuario sembrados. Por ello este candidato no debe publicarse todavía.

`WINDOWS DIFFERENTIAL UPDATER IMPLEMENTED — HYPER-V QA PARTIALLY BLOCKED`

## Repositorio y preservación

- Repositorio canónico: `C:\Users\jerem\suelosar`; rama `main`; HEAD `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`.
- Antes de los cambios de esta continuación, `git status --short --branch` ya contenía numerosos cambios GIS/MapLibre, Córdoba, updater, tests, docs y artefactos sin seguimiento. Se preservaron sin reset/clean, cambio de rama, commit, push ni merge.
- El único cambio de código hecho en esta continuación es `windows/runner/update_helper.cpp`; el otro archivo de repo nuevo es este informe. No se modificaron tests ni el `pubspec.yaml` canónico.
- No se instaló ningún candidato en el host y no se publicó ni subió nada a GitHub.
- Los cuatro checkpoints previos permanecen. Se conserva además `SuelosAR-Windows-QA-PreDifferential-1.8.2+27-20261115` (ID `5892235b-3a9e-4172-947f-bc73749b14dc`). No se restauró ni eliminó ningún checkpoint.

## Defecto encontrado y cambio

El worker comparaba fragmentos de texto JSON con un espacio exacto después de `:`. JSON permite espacios opcionales; el manifiesto válido de staging usaba dos, así que el helper devolvía `validation_failed` antes de aplicar nada.

Se cambió `HasExpectedVersionFields` para comprobar las propiedades `app_version`, `build_number` e `installation_id` tolerando el espacio JSON permitido, manteniendo la comparación de valores y la validación de versión/build. El candidato final compilado contiene esta corrección. La prueba en VM con el manifiesto de dos espacios pasó.

El código productivo ya presente en esta fuente integra el descubrimiento del manifiesto diferencial, la descarga y verificación, el staging, la selección entre Setup y delta, y el handoff al helper. El helper valida baseline y hashes, comprueba que la aplicación esté cerrada, impide workers simultáneos, crea un journal/backup, aplica archivos, verifica inventario y manifiesto y soporta rollback explícito. Eso no equivale todavía a recuperación automática tras pérdida de energía o reinicio: no encontré un disparador de recovery al inicio del sistema.

## Baseline y VM

Verificación final por PowerShell Direct, sin imprimir credenciales:

- VM `SuelosAR-Windows-QA`: `Running`, funcionamiento normal; adaptador sin switch conectado; red del invitado sigue desconectada.
- Invitado `DESKTOP-B15UD9M`, usuario `DESKTOP-B15UD9M\SuelosARQA`.
- Aplicación instalada: `1.8.1+26`; SuelosAR no estaba ejecutándose al cerrar.
- Manifiesto: 436 entradas (432 administradas, 4 no administradas), SHA-256 `0185d3f0a227aa20dcc9853e9a3ee69839a0b969c346d664da4b5f9e0ae7480d`.
- Tras la reversión se recalcularon tamaño y SHA-256 de los 432 archivos administrados: 432 válidos, 0 diferencias. El ejecutable volvió a `ProductVersion=1.8.1+26`.
- Espacio libre final: C: 66,52 GiB; D: 332,02 GiB.

## Build y artefactos del candidato

Se usó la instantánea aislada `C:\Users\jerem\AppData\Local\Temp\SuelosAR-DiffCandidate-182-27-20261115-r2`, que declara `1.8.2+27`; se copió allí únicamente el `update_helper.cpp` corregido y se verificó su SHA-256 antes de compilar.

| Artefacto | Ruta | Tamaño | SHA-256 |
|---|---|---:|---|
| Release Windows x64 MapLibre | `D:\SuelosAR-HyperV-QA\Candidates\1.8.2+27-json-whitespace-fix-20261115\Release` | 436 archivos, 808.738.750 bytes | inventario en `Release-inventory-1.8.2+27.json` |
| `suelosar.exe` | Dentro de `Release` | ProductVersion `1.8.2+27` | véase inventario |
| `suelosar_update_helper.exe` | Dentro de `Release` | 194.560 bytes | `8e6ac50d357a119d1a60abb7c7d2d12b833bc464fa3453995689b0ba37593742` |
| Setup completo | `FullSetup-corrected-version\SuelosAR-Setup-1.8.2+27.exe` | 701.091.140 bytes | `e6964448998fb38e07cf8f1db8a77456e0b878e38fd75fa6262702fe4f5a1c8f` |
| ZIP diferencial | `Differential\SuelosAR-Differential-1.8.2+27-win-x64-maplibre-native.zip` | 9.132.333 bytes | `2a1dfd8bea82fc8b20c8257affc8c5dc2441f2aa5bf5656374bcc228c1721d02` |
| Manifiesto remoto | `Differential\SuelosAR-Differential-Manifest-1.8.2+27-win-x64-maplibre-native.json` | 112.062 bytes | `918f5cbc7075afd0d6033ff3b7c22615232a1c2de5129644c4bb930b452af685` |

Los tres sidecars SHA-256 coinciden con sus archivos. El manifiesto declara esquema independiente de la versión, Windows x64, renderer `maplibre-native`, compatibilidad `suelosar-windows-x64-v1` y baseline mínimo `1.8.1+26`. El paquete final contiene 11 archivos modificados; 0 agregados, 0 removidos y 421 sin cambios administrados. Hay además 4 entradas no administradas en el manifiesto instalado.

El ZIP es 98,7% menor que el Setup completo. Esta es una comparación de tamaños de artefactos; **no** es una medición de bytes HTTP descargados.

Todos los artefactos finales, manifiestos, checksums y la selección correcta están en:

`D:\SuelosAR-HyperV-QA\Candidates\1.8.2+27-json-whitespace-fix-20261115\`

El Setup válido está en `FullSetup-corrected-version`. Se preservó aparte `FullSetup\SuelosAR-Setup-1.8.1+26.exe`, generado por error con el Pubspec del checkout y no consistente con el binario 1.8.2; está identificado como no utilizable en `ARTIFACT-SELECTION.txt`. No se lo usó en pruebas.

## Prueba diferencial real y rollback

Se transfirió el paquete y su staging preparado a una carpeta nueva del perfil de QA mediante PowerShell Direct; no se conectó la red. El worker fue el `suelosar_update_helper.exe` del Release final, verificado por SHA-256 `8e6ac50d...f952f`.

1. Antes de aplicar: `1.8.1+26`, manifest SHA `0185d3f0...7480d`, 432 archivos administrados válidos y ningún proceso SuelosAR.
2. `suelosar_update_helper.exe --differential-worker <argumentos validados>`: **exit 0**. Resultado `1.8.2+27`, manifest SHA `2ea082e6dc787403937ad0f78967ece10924c0c93b941ef788f42bef976e96a7`, `ProductVersion=1.8.2+27`; verificación independiente 432/432, sin errores; journal `committed`.
3. `suelosar_update_helper.exe --differential-rollback <mismos argumentos>`: **exit 0**. Resultado `1.8.1+26`, manifest SHA original `0185d3f0...7480d`; verificación independiente 432/432, sin errores; journal `rolled-back`; log `rollback_after_restart_succeeded`.

La prueba separada con la aplicación abierta fue rechazada por el guard del proceso (`application_still_running_before_apply`); el manifiesto y los archivos de la instalación quedaron en el baseline. Esa evidencia y los demás intentos se conservaron.

Timestamps del directorio de prueba en el reloj del invitado (UTC−06): creado `2026-11-15 17:21:14`; última escritura del journal `17:21:52`. No se tomó un cronómetro separado para la aplicación/rollback.

Evidencia Hyper-V copiada y preservada en:

`D:\SuelosAR-HyperV-QA\Candidates\1.8.2+27-json-whitespace-fix-20261115\HyperV-Evidence\`

Incluye el directorio exacto final `final-candidate-r2`, el log, el journal/backups, estado final y los cinco directorios de intentos previos. En la VM también siguen los directorios de prueba; no se borraron.

## Validación local

| Comando | Salida |
|---|---|
| `flutter build windows --release --no-pub --build-name=1.8.2 --build-number=27 --dart-define=SUelosAR_MAPLIBRE_NATIVE=true` | exit 0; 26,5 s; `suelosar.exe` y helper compilados; advertencias de CMake/MSBuild por build en Temp |
| `dart --packages=.dart_tool/package_config.json tool/build_windows_differential_package.dart --baseline-manifest=… --target-dir=… --output-dir=… --version=1.8.2+27 --renderer=maplibre-native` | exit 0; 0 agregados, 11 modificados, 0 removidos, 421 sin cambios administrados |
| `powershell -File <snapshot>\tool\build_windows_installer.ps1 -IsccPath "C:\Program Files\Inno Setup 7\ISCC.exe" -OutputDir <FullSetup-corrected-version> -BuildDir <Release>` | exit 0; compilación Inno Setup 57,6 s; versión del Setup verificada `1.8.2+27` |
| `flutter test --no-pub test/services/windows_differential_update_test.dart test/services/windows_installation_manifest_test.dart test/services/windows_update_service_test.dart` | exit 0; **74 pruebas** |
| `flutter test --no-pub test/services/windows_update_indicator_controller_test.dart test/windows_update_status_indicator_test.dart test/services/windows_update_success_confirmation_test.dart test/widgets/windows_update_success_dialog_test.dart test/windows_build_configuration_test.dart` | exit 0; **56 pruebas** |
| `dart analyze` sobre los servicios, builder y tests del updater | exit 0; `No issues found!` |
| `dart format --set-exit-if-changed` sobre 10 archivos relevantes | exit 0; 0 archivos cambiados |
| `git diff --check` | exit 0 |

Logs de estas comprobaciones: `D:\SuelosAR-HyperV-QA\Candidates\1.8.2+27-json-whitespace-fix-20261115\BuildEvidence\final-validation\`.

También se preservaron fallos diagnósticos: primer paquete-builder apuntó a un script ausente en la instantánea (exit 254); la transferencia inicial de PowerShell usó un comodín con `-LiteralPath`; una inspección intentó ejecutar `Get-VM` dentro del invitado; y un artefacto Setup inicial salió con nombre/versión 1.8.1 por usar el Pubspec equivocado. Se corrigieron las rutas/procedimientos y se generó el Setup válido indicado arriba. Ninguno de esos intentos fallidos se presenta como una validación exitosa.

## Pendiente antes de considerarlo listo

- No se ejecutó la ruta de producción desde el controlador/UI ni el descubrimiento/descarga HTTP dentro de la VM. No hay release 1.8.2 publicado y la VM se mantuvo desconectada; el ZIP se transfirió como staging local para probar el worker.
- No se midieron bytes HTTP descargados; solo tamaños de artefactos.
- El worker permite rollback explícito y restaura el journal, pero no hay recuperación automática en el siguiente arranque si Windows se reinicia durante el estado `applying`.
- No se probó el broker normal con UAC, cierre/reinicio de la app y confirmación de inicio en la sesión interactiva. El worker fue ejecutado directamente en la sesión administrativa de PowerShell Direct.
- El Setup 1.8.2 se compiló y verificó, pero no se instaló como escenario de recuperación dentro de Hyper-V.
- No se sembraron favoritos/ajustes en esta etapa; no se validó su preservación real. Tampoco se verificaron visualmente MapLibre, mapas provinciales, PDFs ni catálogo. Ejecutar desde PowerShell Direct carga procesos en la sesión no interactiva y no constituye validación visual.
- No se corrió la suite Flutter completa; solo los dos grupos enfocados de 74 y 56 pruebas.
- No se probó eliminación explícita de archivos administrados, archivos nuevos, descarga interrumpida, corrupción de ZIP en VM, cortes durante aplicación, actualizaciones sucesivas, modo online/offline desde la UI ni recuperación de instalación dañada.

La VM queda deliberadamente en `1.8.1+26`, con su manifest original, sin proceso SuelosAR y con la red desconectada. No se debe publicar el candidato hasta cubrir, como mínimo, recuperación al reinicio, flujo de elevación/UI y fallback Setup en VM.

## Veredicto

WINDOWS DIFFERENTIAL UPDATER IMPLEMENTED — HYPER-V QA PARTIALLY BLOCKED
