# Verificación final del actualizador diferencial SuelosAR 1.8.2+27

**Veredicto: `NO LISTA PARA PUBLICAR`**

Esta continuación cerró la validación automatizada del preflight ZIP y repitió la suite completa. No completó el recorrido de distribución HTTP, interfaz/UAC ni una aplicación diferencial real. No se declara una actualización end-to-end ni se recomienda publicar el artefacto anterior.

## Estado inicial y protección

- Repositorio canónico: `C:\Users\jerem\suelosar`.
- Rama: `main`.
- HEAD inicial y final: `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`.
- `pubspec.yaml`: `1.8.2+27`.
- El árbol ya estaba modificado y tenía numerosos archivos nuevos de GIS/MapLibre, Córdoba, updater, pruebas, informes y artefactos. Se conservaron; no se cambió de rama ni se ejecutó reset, clean, stash, commit, push o publicación.
- La única adición al repositorio de esta verificación es este informe. Los logs nuevos están fuera del repositorio en `D:\SuelosAR-HyperV-QA\Evidence\FinalVerification-20261116-01`.
- La validación de versión consultó el endpoint público: `/releases/latest` respondió `v1.8.0` estable (14/11/2026); `/releases/tags/v1.8.2%2B27` respondió HTTP 404. No se publicó ni modificó nada.

## Preflight y seguridad ZIP

La fuente actual contiene `WindowsDifferentialZipPreflight.inspect`, invocado desde `WindowsDifferentialPackageStager.stage` después de comprobar el límite de tamaño y el SHA del archivo y **antes** de llamar a `ZipDecoder` o crear/copiar archivos del staging. La prevalidación lee el directorio central, contrasta su inventario con el manifiesto, y rechaza estructuras, rutas, atributos y tamaños fuera de política. La decodificación posterior usa `verify: true`; después se vuelven a comprobar la lista y los tamaños. La extracción de cada archivo también está sujeta a comprobaciones de tamaño y SHA-256 del manifiesto.

La política acepta únicamente nombres ASCII para evitar ambigüedades de normalización Unicode. Límites: archivo comprimido 512 MiB, expansión total 512 MiB, entrada individual 256 MiB, 1.024 entradas, ruta de 240 bytes y relación de compresión máxima 100:1. Zip64, métodos distintos de Store/Deflate, entradas especiales, enlaces, directorios, campos extra Zip64/Unicode path y metadatos locales/centrales incompatibles se rechazan.

Las pruebas de preflight ejercitaron traversal (`../`), absolutas, UNC, letras de unidad, separadores mixtos, ADS, dispositivos reservados, espacios/puntos finales, Unicode y nombres largos; duplicados por mayúsculas, entradas no declaradas/tamaños distintos, symlink, compresión excesiva, ZIP truncado, directorio central dañado, CRC local incompatible y límite de archivo excesivo. Las pruebas del stager también incluyen hash incorrecto antes de staging. **No son una prueba de ataques en una instalación real ni validan rollback del instalador diferencial.** El CRC real del contenido lo verifica el decoder al leer la entrada; el preflight compara además el CRC declarado en cabecera local y central.

Archivos relevantes presentes en el árbol:

- `lib/services/windows_differential_zip_preflight.dart` (SHA-256 `5DB2DEC45E99F76893EC8A4025807918F48E1F490F9AE0EAE761112109158EE7`).
- `lib/services/windows_differential_update.dart` (SHA-256 `E2FE48543CB91F0EC80C0EF028E277279A1B1E3B7922E17D5FFE0DD8592AFDEC`).
- `test/services/windows_differential_zip_preflight_test.dart` (SHA-256 `717E563A926229CDEF817C3E75E9714AF62C9630112E7EBA64C0FD502CB61DAB`).
- `test/services/windows_differential_update_test.dart` (SHA-256 `AC1EBB218C14618FDF9024B23162068549C4B3058A61F865AC55EED0A296C43F`).

Los cuatro archivos ya estaban en el estado de trabajo al comenzar esta continuación; no se alteraron durante la validación registrada aquí.

## Validación automatizada

| Comando | Resultado | Evidencia |
|---|---:|---|
| `flutter test --no-pub test/services/windows_differential_zip_preflight_test.dart test/services/windows_differential_update_test.dart test/services/windows_installation_manifest_test.dart test/services/windows_update_service_test.dart test/services/windows_update_indicator_controller_test.dart test/services/windows_update_success_confirmation_test.dart test/widgets/windows_update_success_dialog_test.dart test/windows_update_status_indicator_test.dart` | Exit 0; 139 pasaron | `focused-updater-tests.log` y `focused-updater-tests-metadata.txt` |
| `dart analyze lib/services/windows_differential_zip_preflight.dart lib/services/windows_differential_update.dart lib/services/windows_installation_manifest.dart lib/services/windows_update_service_io.dart lib/services/windows_update_indicator_controller.dart test/services/windows_differential_zip_preflight_test.dart test/services/windows_differential_update_test.dart test/services/windows_installation_manifest_test.dart test/services/windows_update_service_test.dart` | Exit 0; sin problemas | `focused-analyze.log` |
| `dart format --set-exit-if-changed` en los 16 archivos Dart del updater, widgets y tests listados en `dart-format-check-metadata.txt` | Exit 0; 0 archivos cambiados | `dart-format-check.log` |
| `flutter analyze --no-pub` | Exit 0; `No issues found!` (83,75 s) | `flutter-analyze-full.log` |
| `git -C C:\Users\jerem\suelosar diff --check` | Exit 0 | `git-diff-check.log` |
| `flutter test --no-pub --dart-define=SUelosAR_UPDATE_PREVIEW=true` | Exit 0; **559 pasaron, 0 fallaron, 1 omitido**, 48,87 s; 16/11/2026 12:26:19–12:27:08 -03 | `full-flutter-suite.log`, stdout, stderr y metadata |

La prueba `Home launcher opens and filters soil memories` aparece y termina dentro de la suite completa. El único omitido continúa siendo `windows_update_tls_live_test.dart`, condicionado por `SUELOSAR_RUN_LIVE_TLS_TEST`; ese test todavía consulta la release pública antigua `v1.7.0`. No cuenta como validación HTTP exitosa. La suite cubre widgets y mocks de servicio, no realiza una descarga TLS real ni inicia UAC.

Todos los logs completos de este bloque, incluidas las salidas vacías de stderr y los códigos/horarios, están en la carpeta de evidencia indicada. No se repitió la suite completa.

## Artefacto y VM

El candidato existente de 15/11 **precede al preflight ZIP actual** y no debe considerarse binario validado con esta protección:

`D:\SuelosAR-HyperV-QA\Candidates\1.8.2+27-final-source-20261115-2315`

- Setup `FullSetup\SuelosAR-Setup-1.8.2+27.exe`: SHA-256 `F25842241222B1510D9CF26F91A3881A7F3C46469901F8A425F096AFEC91025D`; Authenticode `NotSigned`.
- Paquete `Differential\SuelosAR-Differential-1.8.2+27-win-x64-maplibre-native.zip`: SHA-256 `CA08A551D1B3F1F604F25CF95119D1CBBA2D28228601C803894FE3DB95C759B2`.

No se sobrescribió ese candidato. El Release preexistente dentro de `C:\Users\jerem\suelosar\build` ocupa 64,78 GiB en 48.550 archivos; no se compiló encima de él. Se intentó preparar un build-dir temporal externo para D:, pero el control de ejecución rechazó el comando completo antes de iniciarlo (`CreateProcess ... Rejected: blocked by policy`). No hubo código de salida de Flutter porque Flutter no arrancó. La comprobación posterior confirmó que no se creó el enlace/carpeta temporal, no cambió `flutter config` y el árbol `build` permaneció en su ubicación. Por lo tanto no existe un Setup nuevo que incluya el preflight.

Estado de `SuelosAR-Windows-QA`, observado por PowerShell Direct sin abrir la aplicación:

- VM en ejecución; adaptador sin switch conectado.
- Usuario de QA; SuelosAR cerrada y helper no activo.
- Instalación actual `C:\Program Files\SuelosAR\suelosar.exe`, versión de archivo `1.8.2+27`, renderer `maplibre-native`.
- Manifiesto local `1.8.2+27`, 432 archivos administrados; comparación de existencia, tamaños y SHA-256 contra la instalación: **0 faltantes, 0 discrepancias**. SHA-256 del manifiesto: `541725D937460172229B9083AE8DE6E931244118DCA64BBC44E9AACD26E6F078`.
- Se encontraron ocho directorios históricos `suelosar-update-*` (incluye paquetes de QA de 28–48 MB). No se eliminaron ni alteraron porque son evidencia y el pedido exige preservarlos. No había procesos de actualización activos; no se puede afirmar que el directorio temporal esté vacío.
- Checkpoints preservados, entre ellos `SuelosAR-Windows-QA-Validated-1.8.1+26-20261115`, `SuelosAR-Windows-QA-PreFinalSetup-1.8.2+27-20261116` y `SuelosAR-Windows-QA-PostFinalSetupCandidateTest-20261116`. No se restauró ni creó ningún checkpoint en esta verificación.

## Criterios que siguen pendientes

| Criterio | Estado en esta verificación |
|---|---|
| ZIP prevalidado antes del decoder/extracción y regresiones de entradas maliciosas | Validado por inspección de fuente y tests automatizados focalizados; falta integrar esta fuente en un artefacto Windows reconstruido. |
| Cliente HTTP real, metadatos/manifiesto/paquete y contador de bytes contrastado | No validado. La NIC de QA no tiene switch; no hay endpoint de staging configurado. El endpoint público sigue en `v1.8.0`, sin assets `1.8.2+27`. |
| Ahorro real de bytes diferencial vs Setup | No medido por red; el cociente de tamaños de archivos no sustituye bytes recibidos. |
| Descarga desde la interfaz habitual, progreso, estados, cancelación y fallos | No validado en aplicación ejecutable. |
| Consentimiento UAC concedido/rechazado y comunicación real con helper | No validado en la UI. |
| Aplicación diferencial exacta `1.8.1+26 → 1.8.2+27` desde UI | No ejecutada. La VM está actualmente en `1.8.2+27`; el paquete anterior no incorpora el preflight y no se restauró el checkpoint 1.8.1. |
| Persistencia de preferencias/favoritos/archivos tras delta y Setup recovery | No probada en esta verificación. |
| GIS de Buenos Aires, Santa Fe y Córdoba, etiquetas, catálogo y PDFs por inspección visual | No probados. No se abrió VMConnect ni se realizó automatización visual. |
| Instalación/recovery/rollback del artefacto final actual | No validado; no se construyó un candidato nuevo ni se aplicó desde UI. |
| Authenticode | El Setup existente está sin firma. No se encontró ni utilizó certificado de firma. |

La acción mínima para continuar es preparar una ubicación de build externa que Flutter pueda usar sin reemplazar el `build` existente, reconstruir el candidato con la fuente actual, y disponer de un staging HTTPS accesible desde la VM cuyo certificado se confíe explícitamente allí. Después se requiere una sesión interactiva autorizada para recorrer la UI/UAC en un checkpoint 1.8.1+26, con datos QA sembrados y captura visual; el release público no debe alterarse para ello. La firma final necesita un certificado Authenticode legítimo autorizado.

## Resultado final

- La protección ZIP tiene tests focalizados y el código pasa análisis, formato y la suite Flutter completa.
- No hay evidencia de transferencia HTTP real, UI/UAC, aplicación diferencial desde 1.8.1, persistencia real o QA visual. El Setup existente fue producido antes del hardening ZIP.
- No se modificó la versión, el estado de Git, la VM, sus checkpoints, la red, el candidato previo ni sus datos históricos durante esta verificación. No hubo commits, push, tags o publicación.

`NO LISTA PARA PUBLICAR`
