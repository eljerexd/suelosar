# SuelosAR — Build QA con corrección de staging

**Fecha:** 17 de noviembre de 2026

**Estado:** `BUILD QA ACTUALIZADA — PENDIENTE DETECCIÓN MANUAL DE 1.8.2+27`

## Alcance y preservación

Se incorporó a la instalación de Hyper-V únicamente una AOT QA nueva para que el usuario compruebe la detección desde la interfaz normal. La instalación sigue identificada como `1.8.1+26 QA`; el ejecutable y las DLL de la instalación no se reemplazaron. Se preservaron la AOT y el manifiesto previos en la VM, además de un checkpoint anterior al cambio.

No se abrió SuelosAR, no se pulsó Buscar actualizaciones, no se descargó el ZIP desde la aplicación y no se ejecutó el worker. Por eso la detección visual todavía no está demostrada: queda pendiente la comprobación manual indicada al final.

Repositorio: `C:\Users\jerem\suelosar`, rama `main`, HEAD `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`. Se conservaron los cambios preexistentes. En este trabajo el único archivo nuevo dentro del repositorio es este informe; el Setup de producción no se modificó. No hubo commit, push, cambio de rama, reset, clean ni publicación.

## Corrección incluida y validación de seguridad

La copia de código usada para compilar es `D:\SuelosAR-HyperV-QA\QA-Staging-OriginFix-20261117\BuildSource`, basada en el candidato `1.8.1+26`, no en el `pubspec.yaml` actual `1.8.2+27` del repositorio principal. El manifiesto de snapshot tiene 1.356 entradas y SHA-256 `8BFC900B79D930DE96A37808F6D8C5D87744B09EBA03EC66AA8540FEAD5E255A`.

La implementación solo habilita el origen exacto que compile `SUelosAR_UPDATE_STAGING_BASE`: exige HTTPS, el mismo esquema/host/puerto, y las rutas esperadas para el release, tag y nombre de activo. La configuración normal sin ese define conserva GitHub. Las redirecciones de staging quedan limitadas al mismo origen configurado; las de GitHub, a los hosts HTTPS permitidos por el cliente. Las pruebas rechazaron HTTP, un puerto distinto y un host externo.

En la prueba de staging, el cliente seleccionó el paquete diferencial y no solicitó el ZIP. Los tests de servicio conservaron la comparación de versión/build, selección por nombre exacto y restricciones de redirección.

## Compilación QA

Defines utilizados:

```text
SUelosAR_MAPLIBRE_NATIVE=true
SUelosAR_UPDATE_STAGING_BASE=https://127.0.0.1:38443
SUelosAR_UPDATE_REQUIRE_DIFFERENTIAL=true
```

Comando exitoso:

```text
flutter build windows --release --no-pub --dart-define=SUelosAR_MAPLIBRE_NATIVE=true --dart-define=SUelosAR_UPDATE_STAGING_BASE=https://127.0.0.1:38443 --dart-define=SUelosAR_UPDATE_REQUIRE_DIFFERENTIAL=true
```

Terminó con **exit 0** en 589,42 s, entre `2026-11-17T15:24:23.011Z` y `2026-11-17T15:34:12.430Z`. Version/build del snapshot: `1.8.1+26`. AOT nueva: 12.714.888 bytes, SHA-256 `40D850667A6BDB91267FFEDCB33BE22D04A70B65A0C0D78EC14EFE025CCDB384`, guardada en `D:\SuelosAR-HyperV-QA\QA-Staging-OriginFix-20261117\Artifact\app.so`.

La AOT instalada anteriormente tenía SHA-256 `D57ADF5734665E0EB27814104BC20B63F052BF3AF73E75BB225EF373D5D666A3`. Se verificó el backup antes de sustituirla. La primera compilación falló con exit 1 por un árbol generado `.plugin_symlinks` duplicado y obsoleto en la copia QA; el árbol se preservó fuera de la copia y Flutter lo regeneró. El log del fallo y la segunda compilación quedaron conservados; no se limpió ni alteró el candidato original.

Evidencia de compilación:

- `D:\SuelosAR-HyperV-QA\QA-Staging-OriginFix-20261117\windows-build-qa-attempt-2.command.txt`
- `D:\SuelosAR-HyperV-QA\QA-Staging-OriginFix-20261117\windows-build-qa-attempt-2.log`
- `D:\SuelosAR-HyperV-QA\QA-Staging-OriginFix-20261117\windows-build-qa-attempt-2.result.txt`
- Identidad de artefacto: `D:\SuelosAR-HyperV-QA\QA-Staging-OriginFix-20261117\Artifact\QA-BUILD-IDENTITY.txt`
- Snapshot: `D:\SuelosAR-HyperV-QA\QA-Staging-OriginFix-20261117\source-snapshot.sha256.tsv`

El AOT se generó desde el código que incluye la corrección de `windows_update_service_io.dart`; la prueba de configuración pasa con los mismos defines. No se usó ni se alteró el Setup de producción. El ejecutable instalado conserva SHA-256 `F8FDF86D58FE294A20B6540B4872AED477BE57960731C0D7F87CB704B6A1F1A6` y ProductVersion `1.8.1+26`.

## Instalación y manifiesto QA

VM: `SuelosAR-Windows-QA`, estado `Running`, estado operativo normal. Antes de modificarla se creó el checkpoint `SuelosAR-Windows-QA-PreAotOriginFix-20261117`, ID `b88ed4c2-1f02-4835-b898-8fe419d55ae1`. Se conservaron todos los checkpoints anteriores.

Se verificó que SuelosAR, `suelosar_update_helper.exe` y procesos worker estuvieran cerrados. Se sustituyó **solo** `C:\Program Files\SuelosAR\data\app.so`; su ACL quedó igual. La VM conserva la AOT anterior en:

`C:\Users\Public\Documents\SuelosAR-ManualReleaseQA-20261117\QA\AotOriginFix-20261117\app.so.original`

El manifiesto anterior también se preservó en `...\installation-manifest.original.json`. Sus SHA-256 son respectivamente `D57ADF5734665E0EB27814104BC20B63F052BF3AF73E75BB225EF373D5D666A3` y `0614A87FCDE29E0A87367AF45A90E00B49AA9FF60C4B6ECB73261C8BFB3C465E`.

El manifiesto activo quedó con SHA-256 `78338E3349551D144734A2BC5F67033333DED52B197CD32596E123F9F72420B7`, versión/build `1.8.1+26`, renderer `maplibre-native`, 436 entradas e igual `installation_id`. Comparado con el backup, solo cambia la entrada administrada `data/app.so` (tamaño y hash); se volvió a calcular desde el archivo instalado. El hash declarado coincide con la AOT real. El ejecutable y las DLL no cambiaron.

La instalación sigue en `1.8.1+26 QA`; no es una afirmación de que el Setup original contenga la corrección. Es la instalación QA previa con una AOT corregida identificada por separado.

## Regeneración del diferencial desde el manifiesto real

La auditoría encontró que el manifiesto de origen guardado anteriormente (`source-installation-manifest-1.8.1+26-QA.json`) identificaba otra AOT (`24227A72...BD82C5D`), distinta de la que realmente estaba instalada (`D57ADF57...D666A3`). Después de actualizar la AOT, se generó un manifiesto desde la instalación real y se usó ese archivo como baseline. Por esa diferencia y por el cambio del AOT administrado, **no se reutilizó el ZIP anterior**.

Comando corregido:

```text
dart tool/build_windows_differential_package.dart --baseline-manifest="D:\SuelosAR-HyperV-QA\QA-Staging-OriginFix-20261117\Actual-Installed-Baseline-Manifest.json" --target-dir="D:\SuelosAR-HyperV-QA\Candidates\1.8.2+27-final-hardened-20261116-1305\Release" --output-dir="D:\SuelosAR-HyperV-QA\QA-Staging-OriginFix-20261117\DifferentialFrom-InstalledAot-20261117" --version=1.8.2+27 --renderer=maplibre-native
```

Resultado: **exit 0**. `build-manifest.json` registra baseline `1.8.1+26` y SHA-256 `78338E3349551D144734A2BC5F67033333DED52B197CD32596E123F9F72420B7`, idéntico al manifiesto activo de la VM. El paquete pasó verificación ZIP y hashes de cada entrada:

- Release destino: `1.8.2+27`, `windows-x64`, `maplibre-native`, baseline mínimo `1.8.1+26`.
- 432 archivos en el inventario objetivo; 13 entradas modificadas, 0 agregadas y 0 removidas.
- ZIP: 9.164.555 bytes, SHA-256 `CCE706B748A3364279B2DD7ABEF8463C52954DE33BB1738DC88C6D4D4BB9CB3F`.
- Manifiesto diferencial: 112.799 bytes, SHA-256 `DD43F9DCDE7CBE51FB365812A5C340A1C3C1C2E178FE768818AF9C65895B3BCB`.
- `latest.json` actualizado: 6.917 bytes, SHA-256 `B0C79CDD91B2A85039ABF9987A55608703BD6F41E5E51997AA4C631E279CA9FE`; mantiene seis activos y sus rutas.
- La entrada `data/app.so` del destino es SHA-256 `e58ff21f16c18e607ed7fd292a6fcf7e30eebe77ae469e980f2340bda6863ee2`.
- El inventario objetivo, el inventario de las 13 entradas y los nombres de cambios coinciden con el staging previo. El nuevo ZIP se regeneró contra el baseline actual; su SHA cambió, aunque tamaño y lista de archivos se mantuvieron.

El intento inicial con `dart run --no-pub ...` terminó con exit 64: `dart run` no acepta `--no-pub`. Se conservó ese fallo y se ejecutó directamente `dart <script> ...`, con exit 0. No se cambió código para resolverlo.

Se preservó el staging anterior en la VM bajo `...\QA\AotOriginFix-20261117\StagingBackup` y en el host bajo `D:\SuelosAR-HyperV-QA\QA-Staging-OriginFix-20261117\Preserved-Staging-Before-OriginFix-Refresh`. Se actualizó el paquete regenerado, sus sidecars y los digests/tamaños correspondientes en `latest.json`; se conservó el activo del Setup completo sin habilitar su descarga.

## Comprobación del staging

El servidor local sigue corriendo dentro de la VM como tarea `SuelosAR-ManualReleaseQA-Staging-Server-20261117`; proceso observado `staging-server.exe`, PID 7576. La VM está sin conexión externa; el staging loopback HTTPS funciona dentro del guest.

- `GET https://127.0.0.1:38443/healthz`: 200, `ready`, target `1.8.2+27`.
- `GET https://127.0.0.1:38443/repos/eljerexd/Web-SuelosAR/releases/latest`: 200; tag estable `v1.8.2+27`, seis assets. Los campos y URLs no relacionados con hashes/tamaños se preservaron.
- `GET` del manifiesto diferencial por su URL HTTPS: 200; su hash HTTP coincide con el archivo local y con `latest.json`.
- `HEAD` del ZIP diferencial: 200, longitud 9.164.555 bytes. No se hizo GET HTTP del ZIP ni descarga desde la app.
- `HEAD` del Setup completo: 410, como requiere el staging.
- TLS se validó con las llamadas normales de PowerShell, sin omitir la comprobación de certificado. El certificado local `CN=127.0.0.1 SuelosAR Manual Release QA` está instalado en las raíces confiables del guest; thumbprint `171D47A90DAE3E895D5353F2E1E60F57F32B03E1`, vigente hasta el 1 de enero de 2027.

El log HTTP original se conservó y se copió como evidencia de esta validación:

`D:\SuelosAR-HyperV-QA\QA-Staging-OriginFix-20261117\staging-http-after-originfix-validation.jsonl`

SHA-256 `97ECE7102E0617421F2A2200F82431E9F82280327FBE91F2C63852A76ED653CF`.

El log incluye dos sondas diagnósticas a `/latest.json` en la raíz que recibieron 404; esa ruta no es la que usa el cliente. La ruta correcta `/repos/eljerexd/Web-SuelosAR/releases/latest` respondió 200. También registra health 200, manifiesto 200, ZIP HEAD 200 y Setup HEAD 410. El log no se borró ni se reemplazó.

## Validaciones ejecutadas

Todas se ejecutaron en la copia QA aislada `D:\SuelosAR-HyperV-QA\QA-Staging-OriginFix-20261117\BuildSource`:

| Comando | Resultado |
|---|---|
| `flutter test --no-pub --dart-define=SUelosAR_UPDATE_STAGING_BASE=https://127.0.0.1:38443 --dart-define=SUelosAR_MAPLIBRE_NATIVE=true --dart-define=SUelosAR_UPDATE_REQUIRE_DIFFERENTIAL=true test/services/windows_update_staging_configuration_test.dart` | Exit 0; 1/1 pasó. |
| `flutter test --no-pub test/services/windows_update_service_test.dart` | Exit 0; 63/63 pasaron. |
| `dart analyze lib/services/windows_update_service_io.dart test/services/windows_update_staging_configuration_test.dart test/services/windows_update_service_test.dart` | Exit 0; sin errores ni advertencias de analyzer. |
| `dart format --output=none --set-exit-if-changed lib/services/windows_update_service_io.dart test/services/windows_update_staging_configuration_test.dart test/services/windows_update_service_test.dart` | Exit 0; 0 archivos por formatear. |
| `dart tool/build_windows_differential_package.dart ...` | Exit 0; ZIP y manifiesto regenerados desde el baseline instalado y validados. |
| Build Windows QA release indicado arriba | Exit 0. |

Logs de tests y análisis: `D:\SuelosAR-HyperV-QA\QA-Staging-OriginFix-20261117\*-test-final.log`, `focused-analysis-final.log` y `focused-format-final.log`, con sus `.result.txt`. No se ejecutó la suite completa.

## Estado para la comprobación manual

La VM quedó encendida y operativa en `1.8.1+26 QA`. SuelosAR y los workers están cerrados. Se encontraron dos accesos existentes al ejecutable, que se conservaron:

- Escritorio del guest: `C:\Users\SuelosARQA\Desktop\SuelosAR QA - Abrir.lnk`.
- Menú Inicio: `C:\ProgramData\Microsoft\Windows\Start Menu\Programs\SuelosAR.lnk`.

El checkpoint de recuperación permanece disponible. Espacio libre observado: aproximadamente 66,99 GB en C: del guest y 70,27 GB en D: del host después de la compilación y el checkpoint.

Para completar la comprobación pendiente, abrí la VM `SuelosAR-Windows-QA`, iniciá SuelosAR desde el acceso del escritorio, elegí **Buscar actualizaciones** y verificá que aparezca `1.8.2+27` con el paquete diferencial seleccionado. Detenete ahí: no pulses descargar/actualizar ni aceptes UAC en esta validación.

**Limitación:** hasta que esa acción manual ocurra no se puede afirmar que la interfaz ya muestra la oferta. La compilación, configuración, selección del paquete por tests, staging HTTPS, manifiesto y hashes sí quedaron validados.
