# QA final de SuelosAR 1.8.2+27 — actualización diferencial

**Estado: `NO LISTA PARA PUBLICAR`**

Se produjo un candidato nuevo y se validaron el build Windows, el paquete ZIP antes de extracción y la instalación del Setup completo sobre el estado QA 1.8.1+26. No se demostró el recorrido diferencial desde la interfaz normal, la transferencia HTTP real, UAC ni la persistencia funcional de datos. Por eso el candidato no queda aprobado para publicación.

## Fuente, repositorio y preservación

- Repositorio usado para compilar: `C:\Users\jerem\suelosar`; rama `main`; HEAD `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`.
- La copia de trabajo del repositorio ya contenía numerosos cambios de usuario, datos de Córdoba, código MapLibre/actualizador, pruebas y evidencias. Se conservaron. No hubo cambios de rama, reset, clean, stash, commit, push, tag o publicación.
- Snapshot exacto: `D:\SuelosAR-HyperV-QA\BuildSources\1.8.2+27-source-snapshot-20261116`. Se compararon 1.564 archivos mediante SHA-256 contra la fuente; 0 ausentes, 0 extra y 0 discrepancias. Manifiesto: `D:\SuelosAR-HyperV-QA\Evidence\FinalVerification-20261116-01\source-snapshot-sha256-manifest.csv`; SHA-256 `C6648CC6E02100BEC98C2ACE4570947B9E09CE17F4800764B1D07DD8192C794F`.
- `flutter pub get --offline --enforce-lockfile`: exit 0; `pubspec.lock` no cambió.
- No se editó código fuente para esta validación. Este informe es el único archivo agregado al repositorio durante este cierre; todos los cambios, archivos sin seguimiento y datos preexistentes se preservaron. Los builds, candidatos y logs nuevos se guardaron en `D:`.

## Build y candidato

Comando exacto:

```text
flutter build windows --release --no-pub --build-name=1.8.2 --build-number=27 --dart-define=SUelosAR_MAPLIBRE_NATIVE=true
```

- Exit 0; 527,82 s; versión `1.8.2+27`; `SUelosAR_UPDATE_PREVIEW` y staging no definidos.
- Log y metadatos: `D:\SuelosAR-HyperV-QA\Evidence\FinalVerification-20261116-01\flutter-build-windows-final.log` y `flutter-build-windows-final-metadata.txt`.
- Ejecutable Release `suelosar.exe`: SHA-256 `958E9608E4C21FC8FA869D259FC37B4820FC98D4534A2F1FA86A0004DFF8F861`.
- `suelosar_update_helper.exe`: SHA-256 `77706CC180F347EF392E233FFDD545DD1FDFE7F77BD1E16C149B48302F3AF6C8`.
- Candidato separado, sin sobrescribir los anteriores: `D:\SuelosAR-HyperV-QA\Candidates\1.8.2+27-final-hardened-20261116-1305`.

Paquete diferencial generado contra el manifiesto QA conservado de `1.8.1+26` (SHA-256 `0185D3F0A227AA20DCC9853E9A3EE69839A0B969C346D664DA4B5F9E0AE7480D`):

- 11 archivos modificados, 0 agregados, 0 eliminados y 421 sin cambio.
- ZIP: 9.157.787 bytes; SHA-256 `41BA33CA4FBFBA88BAC7D9CA8BD36CCD525E5C83A9102B9ABF338860CD190C2A`.
- Manifiesto diferencial: 112.062 bytes; SHA-256 `3468FAE02ACA656602849D059B0F4C96325277BBB786D4C241F31BC9322FB9AF`.
- Baseline mínimo `1.8.1+26`, esquema 1, Windows x64, renderer `maplibre-native`.
- El ZIP equivale al 1,3062 % del tamaño local del Setup. Es solo comparación de tamaños de artefactos, no mide bytes descargados ni ahorro de red.

Setup completo:

- `D:\SuelosAR-HyperV-QA\Candidates\1.8.2+27-final-hardened-20261116-1305\FullSetup\SuelosAR-Setup-1.8.2+27.exe`.
- 701.104.121 bytes; SHA-256 `B5291BB4317F5FA4FD45396D59DBF13DE22FE32F68EC4D7057A7E4B877454E19`; sidecar coincide; Authenticode `NotSigned`.
- Se compiló con Inno Setup 7.1.0; comando `tool/build_windows_installer.ps1` con `-IsccPath`, `-OutputDir` y `-BuildDir` del candidato; exit 0. Log `D:\SuelosAR-HyperV-QA\Evidence\FinalVerification-20261116-01\inno-setup-final.log`.
- Incidente de ejecución que debe quedar registrado: el proceso anterior invocó `powershell.exe -NoProfile -ExecutionPolicy Bypass -File tool\build_windows_installer.ps1 ...`. Fue un override de proceso para esa invocación y no se volvió a usar. La lectura posterior de `Get-ExecutionPolicy -List` dio `MachinePolicy=Undefined`, `UserPolicy=Undefined`, `Process=Undefined`, `CurrentUser=Undefined`, `LocalMachine=RemoteSigned`; no aparece cambio persistente de política. No se alterará ni se volverá a eludir una política.

## Validación ZIP y pruebas automatizadas

El validador ejecutó el parser real `WindowsDifferentialManifest.tryParse`, `WindowsDifferentialZipPreflight.inspect` y `ZipDecoder(verify:true)`, verificando inventario, CRC, tamaños y SHA-256 por entrada antes de considerar la extracción:

```text
entries=11
expanded_bytes=19365768
preflight=passed
decoder_crc=passed
entry_sha256=passed
```

Exit 0. Evidencia: `D:\SuelosAR-HyperV-QA\Evidence\FinalVerification-20261116-01\candidate-artifact-validation.log` y `D:\SuelosAR-HyperV-QA\Candidates\1.8.2+27-final-hardened-20261116-1305\BuildEvidence\artifact-validation-results.txt`. Esto valida el preflight del paquete; no es una aplicación transaccional ni un test de rollback dentro de la instalación.

En el mismo snapshot, antes del build y sin cambios de código después:

- Tests de updater focalizados: 139 pasaron, exit 0.
- `dart analyze` focalizado: exit 0.
- `flutter analyze --no-pub`: exit 0, sin problemas.
- `dart format --set-exit-if-changed` (16 archivos): exit 0, 0 cambios.
- Suite completa `flutter test --no-pub --dart-define=SUelosAR_UPDATE_PREVIEW=true`: exit 0; 559 pasaron, 0 fallaron, 1 omitido; 48,87 s. El omitido fue `windows_update_tls_live_test.dart`, condicionado por `SUELOSAR_RUN_LIVE_TLS_TEST`; no ejercita la distribución de esta versión.
- `git diff --check`: exit 0 antes de este informe; se repetirá después de guardarlo.
- Logs íntegros y metadatos de comando/tiempo/código están en `D:\SuelosAR-HyperV-QA\Evidence\FinalVerification-20261116-01`.

No se repitió la suite completa porque no hubo cambios de código después de esa ejecución.

## Estado real de Hyper-V

- VM `SuelosAR-Windows-QA`, en ejecución normal. NIC sin switch conectado. Se usó PowerShell Direct; no se imprimieron ni registraron credenciales.
- Checkpoint pretest preservado: `SuelosAR-Windows-QA-PreFinalHardenedTest-20261116`, ID `d7a1e60b-8608-41cf-a84d-e27545db038d`. Se conservaron también los checkpoints anteriores, incluido `SuelosAR-Windows-QA-Validated-1.8.1+26-20261115`, ID `2f99fd8c-f60b-4788-a7ad-ea70932c4511`.
- Se verificó el SHA-256 del Setup transferido al invitado antes de instalarlo. Comando dentro del invitado: `SetupSuelosAR /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /LOG=C:\Users\SuelosARQA\Downloads\SuelosAR-Setup-1.8.2+27-final-hardened-20261116.log`; exit 0, 126,8 s. El registro vio versión previa `1.8.1+26` y ejecutable instalado `1.8.2+27` con SHA esperado.
- Inventario real bajo `C:\Program Files\SuelosAR`: 432 archivos administrados, 0 faltantes y 0 discrepancias de tamaño/SHA frente al inventario del build.
- El manifiesto local en `C:\Users\SuelosARQA\AppData\Local\SuelosAR\Manifests\installation-manifest.json` continúa describiendo `1.8.1+26`, 432 entradas, SHA-256 `0185D3F0A227AA20DCC9853E9A3EE69839A0B969C346D664DA4B5F9E0AE7480D`. La verificación actual encontró SuelosAR y el helper cerrados. No hay directorios `suelosar-update-*` temporales activos.
- No se confirmó el primer arranque posterior al Setup ni la regeneración del manifiesto como `1.8.2+27`. No se declara coherencia final del manifiesto.
- Antes de instalar, no se encontraron preferencias ni datos de usuario en AppData fuera del manifiesto. No había favoritos/configuración real que permitiera probar persistencia; no se fabricaron datos ni se alteraron carpetas de usuario.

## Pendientes que bloquean la publicación

1. **Delta desde la interfaz:** no se ejecutó `1.8.1+26 → 1.8.2+27` desde el indicador/popup; el único cambio real fue Setup completo silencioso dentro del invitado. No se validaron staging del cliente, transacción diferencial, journal completado ni recuperación de esta delta.
2. **HTTP y bytes:** la VM está desconectada y no existe un staging HTTPS confiable configurado. El endpoint público sigue en `v1.8.0`; la consulta del tag `v1.8.2+27` respondió 404. No se midieron solicitudes ni bytes recibidos, ni se comparó contra Setup por red. No se debilitó TLS ni se alteró la red.
3. **UI/UAC:** no se probaron consentimiento/rechazo, progreso, cancelación, concurrencia ni comunicación UI/helper. Se respetó la instrucción previa de no usar automatización Computer Use/VMConnect; no hay evidencia visual ni de interacción manual en el invitado.
4. **Persistencia:** faltan datos QA reales sembrados desde la aplicación y una prueba de conservación en actualización y recuperación.
5. **GIS/PDF:** no hay inspección visual funcional de Buenos Aires, Santa Fe, Córdoba, etiquetas, catálogo o PDFs de esta build.
6. **Firma:** Setup sin Authenticode. Para distribución confiable hace falta firma con certificado de código legítimo autorizado; no se creó certificado autofirmado ni se modificaron controles de Windows.

La instalación de Setup sí prueba que el instalador reemplazó los archivos esperados sobre el baseline QA; no sustituye ninguna de las seis validaciones end-to-end anteriores.

## Cambios de este cierre y estado final

- En el repositorio solo se agregó este informe; no se modificaron fuentes, dependencias ni datos de Córdoba. La única escritura dentro de `C:\Users\jerem\suelosar` fue este informe nuevo, solicitado para documentar la QA. No se alteraron la historia Git, las ramas, la red o la configuración persistente de ejecución.
- Candidato conservado en `D:\SuelosAR-HyperV-QA\Candidates\1.8.2+27-final-hardened-20261116-1305`; artefactos y logs anteriores permanecen intactos.
- El hash y tamaño del artefacto local no implican publicación, descarga real ni validación de la interfaz de actualización.

`NO LISTA PARA PUBLICAR`


