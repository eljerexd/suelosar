# Auditoría de la prueba manual del actualizador diferencial — 16/11/2026

## Veredicto

**B. ACTUALIZACIÓN FALLIDA** para la aceptación funcional de esta prueba. La actualización diferencial **sí se aplicó y confirmó transaccionalmente** como `1.8.2+27`, pero el usuario informa que el GIS no carga. El fallo visual no queda explicado por los registros disponibles. También queda pendiente limpiar una tarea de recuperación diferida; no se modificó ni eliminó.

## Alcance y preservación

La auditoría fue de solo lectura. No se volvió a buscar ni descargar una actualización, no se ejecutó el helper, no se abrió ni cerró SuelosAR, no se reinició/restauró la VM y no se cambió red, código, instalación o historial Git. El usuario confirmó durante la auditoría que la actualización funcionó y que lo único observado que no carga es el GIS.

- Repositorio: `C:\Users\jerem\suelosar`, rama `main`, HEAD `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`.
- Ya existían numerosos cambios modificados y archivos no rastreados, incluidos cambios de Córdoba, MapLibre y el actualizador. Se preservaron. Este informe es el único archivo nuevo del repositorio en esta auditoría.
- VM `SuelosAR-Windows-QA`: en ejecución, estado normal; sesión `SuelosARQA` activa al último chequeo. No se alteraron checkpoints.
- El proceso actual `suelosar.exe` (PID 9396) estaba activo y respondía. No se interactuó con él.
- La carpeta del staging conserva `fullSetupDownloadEnabled=false`; el servidor atiende en loopback. No se pidió ni transfirió el Setup completo.

## Identidad y resultado instalado

Antes de la acción manual, el preflight preservado registró el origen QA `1.8.1+26`, renderer `maplibre-native`, 432 archivos administrados y el destino `v1.8.2+27`. La aplicación recibió metadata de release y el manifiesto diferencial, consultó el ZIP y luego descargó ese paquete.

Identidad del origen QA, tomada del informe de preparación anterior (no se modificó el binario): Setup de transición 1.8.1+26 SHA-256 4AE3238A1C3F55E04687116C2EB439C42136304BDC124DC836F9CAB5C6804823; ejecutable instalado inicial SHA-256 88C4C8FB46C723E08D26A6D3E20EFB1961EB6240F18BEF80E71CDA1D57D4CA62; manifiesto inicial real SHA-256 643CAB328C0C37774DAD8DD989556E1D38BE3BB3030951ADAFAA49FF780B1F3D.

Estado leído directamente de la VM después de la prueba:

| Dato | Resultado |
|---|---|
| Ejecutable | `C:\Program Files\SuelosAR\suelosar.exe` |
| FileVersion/ProductVersion | `1.8.2+27` |
| SHA-256 del ejecutable | `958E9608E4C21FC8FA869D259FC37B4820FC98D4534A2F1FA86A0004DFF8F861` |
| Manifiesto local | `%LOCALAPPDATA%\SuelosAR\Manifests\installation-manifest.json` |
| SHA-256 del manifiesto local | `6895AAA240EBD6F3D4C2418C127AFB3FB2325D217E14EA2C4D00395FE5189C82` |
| Versión/build, esquema, renderer | `1.8.2` / `27`, esquema `1`, `maplibre-native` |
| Inventario | 436 entradas, 432 administradas |
| ID de instalación | `d83b84931c69cd352844998a9c54f79bf3a0` |

El manifiesto destino de la transacción tiene exactamente el mismo SHA-256 que el manifiesto local instalado. El ZIP descargado concuerda con el SHA declarado tanto en el manifiesto remoto como en el registro de transacción.

## Descarga, selección y validación del paquete

El log HTTP del staging registra, para la acción manual del 16/11/2026:

- `20:05:49.8875809Z`: `GET /repos/eljerexd/Web-SuelosAR/releases/latest`, HTTP 200, 3.019 bytes.
- `20:05:49.9012285Z`: `GET .../SuelosAR-Differential-Manifest-1.8.2+27-win-x64-maplibre-native.json`, HTTP 200, 112.062 bytes.
- `20:06:21.6049931Z`: nueva obtención del manifiesto, HTTP 200, 112.062 bytes.
- `20:06:25.8145841Z`: `GET .../SuelosAR-Differential-1.8.2+27-win-x64-maplibre-native.zip`, HTTP 200, **9.157.787 bytes** (duración reportada por el servidor: 77,06 ms).
- No existe una solicitud GET al asset `SuelosAR-Setup-1.8.2+27.exe`; no hubo respuesta 410 porque el Setup no se solicitó. El paquete fue el ZIP diferencial.

Los 9.157.787 bytes son el cuerpo del ZIP informado por el servidor, no una medición de bytes de red incluyendo TLS. El staging también registró los cuerpos de metadata anteriores. El ZIP es aproximadamente 1,31 % del Setup completo de destino de 701.104.121 bytes, según la identidad de artefactos de la preparación QA.

Identidad y preflight del paquete:

- Archivo: `SuelosAR-Differential-1.8.2+27-win-x64-maplibre-native.zip`
- SHA-256: `22CB4BF4ED57B25B9E46C877EA5B63ED8180F38B1093C4271950B64A0200B9D6`
- Tamaño: 9.157.787 bytes.
- Baseline/destino del manifiesto: `1.8.1+26` → `1.8.2+27`.
- Entradas ZIP: 11; preflight de rutas, estructura/CRC y SHA de las 11 entradas: **PASS**, exit code `0`.
- Reproducción de solo lectura del preflight sobre una copia forense del ZIP y manifiesto, usando `WindowsDifferentialZipPreflight` y el parser endurecido del snapshot QA: **PASS**, exit code `0`; salida preservada en `D:\SuelosAR-HyperV-QA\Evidence\ManualDifferentialAudit-20261116-171427\PreflightReplay\preflight-replay.log`.

La metadata remota declara 11 archivos modificados, 0 agregados y 0 eliminados. El cotejo entre manifiestos anterior/destino encontró **421 sin cambios**. `apply.tsv` contiene los mismos 11 paths modificados; el journal tiene 11 entradas y `remove.txt` está vacío.

## Aplicación, elevación y transacción

El registro de transacción preservado identifica:

- Baseline `1.8.1+26`, destino `1.8.2+27`.
- SHA-256 del ZIP `22cb4bf4…0200b9d6` y del manifiesto remoto `f5929c1b…667521ef`.
- Manifiesto destino `6895aaa2…fe5189c82`, igual al manifiesto local final.
- `rollback\transaction.state`: `committed`.
- Log: `recovery_task_cleanup_deferred_after_confirmation`.

En el snapshot QA, el broker normal de la aplicación usa `ShellExecuteExW` con verbo `runas`; el worker rechaza la ejecución si `IsElevated()` es falso. El worker escribe `committed` después de verificar el inventario destino y escribir el manifiesto. El broker solo escribe `recovery_task_cleanup_deferred_after_confirmation` después de que el worker devuelve `0`, inicia la aplicación destino y esta confirma el inicio. Por tanto, el código `0` del worker y la confirmación del arranque quedan **establecidos indirectamente por el estado y la rama del código**, aunque no hay un registro independiente que imprima el código de salida ni el consentimiento visual del diálogo UAC. La elevación efectiva sí ocurrió; no se encontraron eventos Security 4688/4689 de esa ventana que permitan una prueba independiente del diálogo.

Quedó registrada la tarea `SuelosAR-Differential-Recovery-0142484ff104f96aff406aa588cc2200`, en estado `Ready`, con principal `SYSTEM`/nivel `Highest`, disparador de inicio de Windows y `LastTaskResult=0x00041303` (todavía no ejecutada). El journal está en `committed`, así que no hay una aplicación parcial que requiera rollback; sí quedó pendiente el intento de limpieza de la tarea/artefactos. Se preservaron deliberadamente el directorio de update, staging, backups y journal. No se intentó limpiar la tarea.

## Integridad de la instalación

Se compararon los **432 archivos administrados reales** bajo `C:\Program Files\SuelosAR` contra tamaño y SHA-256 del manifiesto final: **432/432 coinciden, cero faltantes, cero diferencias de tamaño/hash**. El hash del ejecutable coincide también con la entrada del manifiesto. El listado `target-verify.tsv` contiene 432 filas y coincide exactamente con las rutas, tamaños y hashes administrados del manifiesto destino.

El escaneo encontró seis archivos físicos fuera del conjunto administrado: cuatro entradas declaradas expresamente como no administradas en el manifiesto (`data/icudtl.dat`, `firebase_core_plugin.lib`, `suelosar.exp`, `suelosar.lib`) y dos archivos de desinstalación de Inno Setup (`unins000.dat`, `unins000.exe`). No se contaron como corrupción ni se tocaron.

Resultado de cruce de manifiestos y listas, preservado en `D:\SuelosAR-HyperV-QA\Evidence\ManualDifferentialAudit-20261116-171427\manifest-crosscheck.txt`:

```text
previous_managed=432
target_managed=432
added=0
modified=11
removed=0
unchanged=421
target_verify_entries=432
target_verify_matches_manifest=True
apply_entries=11
apply_matches_modified=True
journal_entries=11
remove_entries=0
transaction_state=committed
```

## Estado funcional del GIS

**Observación del usuario:** la actualización terminó y las demás partes probadas funcionan, pero el GIS no carga. Se registra como fallo funcional del resultado QA; no se atribuye automáticamente a corrupción del paquete porque los 432 hashes administrados coinciden.

La auditoría no volvió a abrir la aplicación ni tomó control de la ventana. El proceso de SuelosAR está vivo y responde, pero no hay captura visual ni log posterior al update que identifique por qué el GIS no aparece. El log de primer inicio preservado de la build origen `1.8.1+26`, anterior a esta actualización y ejecutado en sesión no interactiva, contiene errores de creación de superficie/contexto (`SwapChain11`, EGL Context Lost, Impeller no pudo determinar GL y `Failed to create platform view rendering surface`). Esto hace plausible una limitación gráfica de Hyper-V, pero **no demuestra** que sea la causa del fallo reportado en `1.8.2+27`.

No se verificaron visualmente mapas, polígonos, PDFs ni selección. Los eventos de Aplicación/Task Scheduler consultados en torno al update no aportaron eventos relevantes; la ausencia de eventos no prueba que la vista GIS funcionara.

## Comandos y resultados de auditoría

No se ejecutó una nueva actualización ni pruebas de rendimiento. Comandos de lectura/validación relevantes:

| Comando/operación | Resultado |
|---|---|
| `Get-VM -Name SuelosAR-Windows-QA` y estado de integración/checkpoints | Exit `0`; VM `Running`, funcionamiento normal; no se alteraron checkpoints. |
| Primer `New-PSSession -VMName ...` | Falló con “remote session might have ended”; no llegó a ejecutar consultas ni cambió la VM. |
| Segundo `New-PSSession` + `Invoke-Command` (identidad del guest) | Exit `0`; conexión PowerShell Direct a `DESKTOP-B15UD9M` como `SuelosARQA`. |
| Auditoría PowerShell Direct de manifiesto y SHA-256 de los 432 archivos administrados, proceso, journal y tarea | Exit `0`; cero discrepancias; proceso activo/responsivo; journal `committed`. |
| `dart --packages="<snapshot QA>\\.dart_tool\\package_config.json" validate-package-preflight.dart <manifiesto>` sobre copia preservada | Exit `0`; 11 entradas, CRC/preflight y 11 SHA válidos. Comando y salida en `PreflightReplay\preflight-replay.log`. |
| Cruce local de manifiestos, `target-verify.tsv`, `apply.tsv`, journal y `remove.txt` | Exit `0`; resultado en `manifest-crosscheck.txt`. |
| Consultas de eventos Security 4688/4689, Application y Task Scheduler para la ventana | Sin eventos coincidentes; no permiten verificar directamente el diálogo UAC ni diagnosticar el GIS. |
| `flutter test`, `flutter analyze`, apertura visual de la app | No ejecutados en esta auditoría. |

## Evidencias preservadas

- Copia forense de logs y transacción: `D:\SuelosAR-HyperV-QA\Evidence\ManualDifferentialAudit-20261116-171427\`.
- HTTP staging: `ManualLogs\staging-http.jsonl`.
- Journal, estado, paquete, manifests, verify lists y backups: `UpdateTransaction\`.
- Manifiesto final: `FinalManifest\installation-manifest.json`.
- Reproducción del ZIP: `PreflightReplay\`.
- Comparación reproducible de inventarios: `manifest-crosscheck.txt`.
- Evidencia de preflight y preparación anterior: `D:\SuelosAR-HyperV-QA\Evidence\ManualDifferentialTest-20261116\actual-package-zip-preflight-final.log`, `manual-launch-check.jsonl`, `launcher-preflight.json` y `qa-first-start.stderr.log`.

## Conclusión

El mecanismo diferencial —detección del release, descarga del ZIP, validación, aplicación elevada, confirmación del nuevo ejecutable y consistencia de los 432 archivos administrados— quedó respaldado por evidencia directa y por el estado `committed`. El Setup completo no fue descargado. La tarea de limpieza/recovery quedó diferida y preservada.

La prueba completa **no se acepta como exitosa** porque el usuario observó que el GIS no carga. La causa queda abierta: hay errores gráficos previos en esta VM, pero no hay telemetría visual ni log de la ejecución actual que vincule ese problema con Hyper-V o con la actualización. No se cambió ni reparó la instalación.

**B. ACTUALIZACIÓN FALLIDA**

