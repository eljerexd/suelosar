# Auditoría del rechazo del baseline diferencial

**Fecha:** 17 de noviembre de 2026
**Estado:** `DIAGNÓSTICO PARCIAL — VM NO APTA PARA OTRA PRUEBA`

## Conclusión

El mensaje de baseline no fue causado por una diferencia entre el manifiesto de origen y el paquete. Antes de la primera aplicación, los hashes del manifiesto instalado, el manifiesto de origen, `previous-manifest.json` y `previous_manifest_sha256` del paquete eran idénticos. El worker aceptó esa validación inicial.

La evidencia demuestra que una ejecución anterior del worker reemplazó parcialmente **7 de 13 archivos** y luego falló al aplicar el siguiente elemento. El intento de rollback falló y el journal quedó en estado `applying`. Los intentos posteriores detectaron correctamente que los archivos ya no correspondían al baseline original y los rechazaron antes de volver a iniciar el worker. Por tanto, el mensaje observado es la protección correcta frente a una instalación parcialmente modificada; no se debe debilitar.

No se pudo establecer por qué falló la operación de aplicación del octavo elemento: el log solo contiene `file_apply_failed`, sin ruta ni `GetLastError`. La VM no está en un baseline limpio y no regeneré el paquete contra ese estado mezclado. No ejecuté la actualización, el worker, Setup, rollback ni restauración de checkpoint durante esta auditoría.

## Estado protegido

- Repositorio usado: `C:\Users\jerem\suelosar`, rama `main`, HEAD `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`.
- El árbol ya tenía numerosos cambios y archivos sin seguimiento. Se conservaron; no se cambió de rama ni se hizo commit, push, reset o clean.
- La carpeta declarada como worktree `C:\Users\jerem\.codex\worktrees\5f76\suelosar` no contiene `.git`; por eso la inspección y los cambios de interfaz solicitados se realizaron en el repositorio válido anterior.
- VM: `SuelosAR-Windows-QA`. La app y el usuario QA estaban cerrados/desconectados en la última consulta. El EXE sigue en `1.8.1+26`, SHA-256 `F8FDF86D58FE294A20B6540B4872AED477BE57960731C0D7F87CB704B6A1F1A6`, mientras que la AOT y seis DLL/recursos administrados ya son del destino (siete archivos en total). El manifiesto local capturado sigue declarando el origen. La transacción preservada indica `applying`; la tarea de recuperación quedó `Ready`.
- Evidencia original preservada en `D:\SuelosAR-HyperV-QA\BaselineMismatchEvidence-20261117-1601`. El cruce de hashes en vivo, solo lectura, está en `D:\SuelosAR-HyperV-QA\UpdaterUiNoVersionValidation-20261117\baseline-live-hash-crosscheck.tsv` y su resumen.

## Manifiestos y artefactos comparados

| Elemento | Identidad comprobada |
|---|---|
| Manifiesto de origen usado al generar el ZIP | `D:\SuelosAR-HyperV-QA\QA-Staging-OriginFix-20261117\Actual-Installed-Baseline-Manifest.json`; 161.586 bytes; SHA-256 `78338E3349551D144734A2BC5F67033333DED52B197CD32596E123F9F72420B7`; versión `1.8.1+26`; 436 entradas, 432 administradas. |
| Manifiesto local capturado de la VM antes del intento | `BaselineMismatchEvidence-20261117-1601\manifest\installation-manifest.json`; mismo SHA-256 de origen. |
| Manifiesto conservado por la transacción | `BaselineMismatchEvidence-20261117-1601\updates\previous-manifest.json`; mismo SHA-256 de origen. |
| Baseline declarado por metadatos del ZIP | `previous_manifest_sha256=78338E...F72420B7`, `baseline_version=1.8.1+26`; coincide con los tres elementos anteriores. |
| AOT QA incluida en el baseline | `D:\SuelosAR-HyperV-QA\QA-Staging-OriginFix-20261117\Artifact\app.so`; 12.714.888 bytes; SHA-256 `40D850667A6BDB91267FFEDCB33BE22D04A70B65A0C0D78EC14EFE025CCDB384`. |
| Snapshot de fuente de build | `D:\SuelosAR-HyperV-QA\QA-Staging-OriginFix-20261117\source-snapshot.sha256.tsv`; hash del inventario `8BFC900B79D930DE96A37808F6D8C5D87744B09EBA03EC66AA8540FEAD5E255A`. |
| Manifiesto de destino | SHA-256 `8459a1e896a2bcbc51c5a924c4402c912f8d8e2e8efa3585b1a4c5cba9dc78d4`; 432 archivos administrados, 13 modificados, 0 nuevos y 0 eliminados. |
| Manifiesto remoto empaquetado | SHA-256 `DD43F9DCDE7CBE51FB365812A5C340A1C3C1C2E178FE768818AF9C65895B3BCB`; 112.799 bytes. |
| Snapshot destino del paquete | `D:\SuelosAR-HyperV-QA\Candidates\1.8.2+27-final-hardened-20261116-1305\Release`; versión `1.8.2+27`, `windows-x64`, `maplibre-native`. |
| ZIP diferencial preservado | `D:\SuelosAR-HyperV-QA\QA-Staging-OriginFix-20261117\DifferentialFrom-InstalledAot-20261117\SuelosAR-Differential-1.8.2+27-win-x64-maplibre-native.zip`; 9.164.555 bytes; SHA-256 `CCE706B748A3364279B2DD7ABEF8463C52954DE33BB1738DC88C6D4D4BB9CB3F`. El hash de `differential-update.json` coincide con el ZIP preservado en el directorio de la transacción. |

La compilación de la AOT terminó el 17/11 entre 15:24:23Z y 15:34:12Z. La AOT instalada antes del reemplazo tenía SHA-256 `D57ADF5734665E0EB27814104BC20B63F052BF3AF73E75BB225EF373D5D666A3`; el backup se preservó. Una preparación anterior había generado un manifiesto con otra AOT (`24227A72...BD82C5D`), discrepancia que se corrigió antes de crear este ZIP: el paquete actual usa `Actual-Installed-Baseline-Manifest.json`, recalculado tras instalar la AOT QA `40D850...DB384`. El paquete se generó después, con origen `1.8.1+26` y destino `1.8.2+27`. El reemplazo de la AOT y la regeneración del manifiesto de origen quedaron sincronizados; no son la diferencia actual. El ZIP tiene 13 cambios modificados; no declara entradas nuevas ni eliminadas.

## Archivos que no coinciden en la VM

La consulta de solo lectura del 17/11 entre 16:31:11.607Z y 16:31:16.923Z hasheó los 432 archivos administrados. Encontró 7 diferencias y 0 faltantes. En cada caso, el archivo real coincide exactamente en tamaño y SHA-256 con el archivo **de destino** indicado por `apply.tsv`, no con el origen:

| Ruta | Clasificación | Origen esperado (bytes; SHA-256) | Real en VM (bytes; SHA-256) | Resultado |
|---|---|---|---|---|
| `app_links_plugin.dll` | `native-library` | 149.504; `4e0be6a9606177ad9416e8eab24ca0930b00a00e0f9ef74ee8f5f3a37e0727f5` | 149.504; `ebe4edf3995108c26d57cf0b8c01e216ff7a6a22f9a5fb552634c9b3b65bb723` | coincide con destino |
| `data/app.so` | `runtime` | 12.714.888; `40d850667a6bdb91267ffedcb33be22d04a70b65a0c0d78ec14efe025ccdb384` | 12.370.824; `e58ff21f16c18e607ed7fd292a6fcf7e30eebe77ae469e980f2340bda6863ee2` | coincide con destino |
| `data/flutter_assets/NativeAssetsManifest.json` | `application-resource` | 225; `16d7d34a7360f764176f0296edc3015e50ad3d97caf5fa419f1f46312c796cc3` | 225; `9bbb74cde09c1e7ad04057f89e0b80cfa8466b645249086ef0bbb70bb00975df` | coincide con destino |
| `data/flutter_assets/fonts/MaterialIcons-Regular.otf` | `application-resource` | 9.872; `e8e146a9311cc15c83e6ee7a34a4f39be763d4fee8ac0007d1db94d4dde93927` | 9.512; `8d02a727fcfa96de24ad25561759b2d1935bea4d8e9966b92386b78ce135312e` | coincide con destino |
| `geolocator_windows_plugin.dll` | `native-library` | 152.064; `d19bd674f1842dd0fd37c5d52eda87188a49d296687431490139eb758eff1980` | 152.064; `90442d2ab695f703328dd5973b1b15bd03a9ca8777dcf87a51a15105b0189b66` | coincide con destino |
| `maplibre_native_plugin.dll` | `native-library` | 81.920; `dc02f5f462d47012d1912e0c94143dee147ade46b51f0c8acb694d1b5639a7e6` | 81.920; `980445efaf28c589e232393ccc48b4c10f6269f98799abcb046f730eb4a214e8` | coincide con destino |
| `rhttp.dll` | `native-library` | 5.010.432; `613560b1e8d1246a0f231bcc1d0e80852fbc04d3af713b18292ff9b0c3ff29ad` | 5.010.432; `d3b2afa3f21cfe608b24c18e4957025be61f43ee08507819b603d7e8938fde3a` | coincide con destino |

Los siete nombres son las primeras siete filas de `apply.tsv` ordenado. La fila siguiente es `screen_retriever_windows_plugin.dll`; la copia o verificación de esa entrada —o una de sus validaciones de ruta— es el primer punto compatible con `file_apply_failed`. El log no registra cuál de esas operaciones falló ni su error de Windows, así que no se atribuye la causa a bloqueo, permisos, antivirus ni disco.

## Protocolo y localización del rechazo

`windows/runner/update_helper.cpp` contiene dos validaciones relevantes:

1. `ApplyDifferential` llama `ValidateDifferential(paths, true)` antes de crear la transacción. Esa validación pasó: se creó el journal y el estado cambió a `applying`.
2. Al fallar una operación dentro del ciclo de aplicación, la línea 1525 registra solo `file_apply_failed`. El código intenta `RestoreJournal`; el log resultante es `rollback_failed`. El estado guardado sigue siendo `applying`.
3. Al volver a solicitar la actualización, el broker valida tras cerrar la aplicación (`ValidateDifferential(paths, true)`, alrededor de la línea 1752). Detecta los siete archivos distintos del baseline y registra `post_shutdown_validation_failed`, muestra el mensaje citado y retorna antes de iniciar el worker elevado. Las solicitudes posteriores repitieron esa misma protección.

No se encontró evidencia de escritura de archivos administrados por preferencias de usuario. El cambio de siete archivos concuerda con la lista de aplicación y sus hashes objetivo. La AOT de QA fue contemplada por el manifiesto, no es una diferencia previa accidental.

## Corrección, pruebas y staging

No hice un cambio de código ni reconstruí el ZIP: el punto de fallo de aplicación original carece de ruta/error Win32 y la VM ahora contiene una mezcla de origen/destino. Generar un manifiesto desde ese estado lo legitimaría incorrectamente como origen. No modifiqué inventarios, checks, validación, Setup o staging. No ejecuté solicitudes HTTP nuevas; el estado HTTP 410 del Setup pertenece a validaciones anteriores y no se repitió después de esta falla.

Por la misma razón no es seguro probar ahora el camino de baseline correcto en el worker real. Los tests de servicio/manifiesto existentes (87/87, exit 0; log `D:\SuelosAR-HyperV-QA\UpdaterUiNoVersionValidation-20261117\updater-core-tests.log`) cubren comparación y preparación, pero no reproducen el fallo nativo ni demuestran rollback en esta VM. No agregué una prueba que simule éxito del worker sin poder validar el ciclo real.

Evidencia principal conservada, sin sobrescribir:

- `D:\SuelosAR-HyperV-QA\BaselineMismatchEvidence-20261117-1601\updates\differential-update.log` (`file_apply_failed`, `rollback_failed`, tres `post_shutdown_validation_failed`).
- `...\updates\apply.tsv`, `differential-update.json`, `previous-manifest.json`, `target-manifest.json`, `previous-verify.tsv`, `target-verify.tsv`.
- `...\updates\rollback\journal.tsv`, `transaction.state`, backups y archivos staged.
- `D:\SuelosAR-HyperV-QA\UpdaterUiNoVersionValidation-20261117\baseline-live-hash-crosscheck.tsv` y `baseline-live-hash-crosscheck-summary.txt`.

**Estado final:** la protección rechazó la reintento correctamente, pero el baseline no está restaurado ni validado. No está lista una nueva prueba manual. Hace falta una recuperación aprobada que restaure una instalación auténtica y coherente de `1.8.1+26`, preservando primero toda la transacción; después deberá repetirse el preflight de hashes y la investigación del error de aplicación antes de servir otro ZIP.

**Resultado:** `BASELINE MISMATCH EXPLICADO — RECUPERACIÓN REQUERIDA`
