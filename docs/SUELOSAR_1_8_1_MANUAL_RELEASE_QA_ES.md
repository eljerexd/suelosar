# SuelosAR 1.8.1 — Preparación de QA manual de release

**Fecha:** 17 de noviembre de 2026  
**Resultado:** `ENTORNO PREPARADO — PENDIENTE VALIDACIÓN MANUAL DEL USUARIO`

## Estado del repositorio y preservación

La preparación se realizó sobre la VM QA existente y los artefactos indicados, sin recompilar el Setup de producción. La inspección Git se hizo en el repositorio canónico `C:\Users\jerem\suelosar` porque el directorio de worktree abierto en esta sesión no contiene `.git`.

- Rama: `main`
- HEAD: `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`
- El árbol ya tenía múltiples modificaciones y archivos no rastreados anteriores a esta tarea. Se preservaron; no se hizo reset, clean, commit, push, cambio de rama ni modificación del repositorio de distribución.
- No se modificó código fuente de producción. El único archivo nuevo del repositorio es este informe.

## Artefactos y método de migración

Candidato final indicado:

`D:\SuelosAR-HyperV-QA\Candidates\1.8.1-Release-Candidate-Final-20261116-2348\PublicationAssets`

| Artefacto | Identidad comprobada |
|---|---|
| Setup 1.8.0 público | `SuelosAR-Setup-1.8.0.exe`; SHA-256 `2149C392FFC3809E082730E0CC946C9FFD3C0C0661307CF4A4AE2450D77C882B`; coincidió con el checksum publicado |
| Setup final 1.8.1 | `SuelosAR-Setup-1.8.1.exe`; SHA-256 `09BBC7F27FE0DBF900FA9428464521A7CF9FDDDA85CF5AEE1C2373929D913FA8`; sidecar coincidente; metadatos del ejecutable `1.8.1+26` |
| Target completo 1.8.2 | SHA-256 declarada `B5291BB4317F5FA4FD45396D59DBF13DE22FE32F68EC4D7057A7E4B877454E19`, tamaño 701,104,121 bytes. El ejecutable no se habilitó en staging: el servidor devuelve HTTP 410 para ese activo. |

La migración fue una instalación manual de Setup dentro de `SuelosAR-Windows-QA`, no una actualización automática. Se restauró el checkpoint activado previo a migración, se instaló el Setup auténtico 1.8.0 y luego se ejecutó encima el Setup final 1.8.1. Ambos logs de Inno Setup terminan con `Installation process succeeded`; el Setup 1.8.1 devolvió resultado final 0 y no requirió reinicio. Se verificó `C:\Program Files\SuelosAR\suelosar.exe` con `ProductVersion 1.8.1+26`.

La restauración usada fue `SuelosAR-Windows-QA-PreMigration-Activated-20261115` (ID `130a53ea-8822-4ce3-9a73-09209eb637ab`). Se preservaron el estado anterior del usuario (`SuelosAR-Windows-QA-PreManualReleaseQA-Current-20261117`, ID `f4e940c6-61b9-4464-a1b7-f9592a60bcbf`) y todos los checkpoints existentes. Al final se creó `SuelosAR-Windows-QA-ManualReleaseQA-Prepared-20261117` (ID `10daa007-52c3-4b60-b7c1-9a26b96d2e30`). Windows quedó activado según las comprobaciones de estado ya realizadas; no se tocaron licencia ni activación.

El estado base restaurado no tenía una instalación SuelosAR ni datos de usuario previos. Por eso no había favoritos o preferencias de 1.8.0 que se pudieran comparar: **la preservación de datos preexistentes queda pendiente de una prueba con datos reales del usuario**, no se fabricaron preferencias. El primer inicio sí generó el manifiesto local real.

## Manifiesto e integridad instalada

En el primer arranque de producción se creó:

`C:\Users\SuelosARQA\AppData\Local\SuelosAR\Manifests\installation-manifest.json`

- Versión/build: `1.8.1+26`
- Plataforma/renderizador: `windows-x64` / `maplibre-native`
- Esquema 1; 436 entradas (432 administradas y 4 no administradas)
- SHA-256 del manifiesto de primer arranque: `CBD40ABF6FE98D68435C2198E3BEC90A2647B6A7107064B905D7C825EE291C47`
- Inventario comparado con `runtime-inventory.sha256.tsv` del candidato: 436 filas, 0 discrepancias de tamaño/hash.
- El Setup de producción instaló la DLL de Flutter y el plugin MapLibre; también se observó `d3d10warp.dll` cargada durante el primer proceso.
- Los seis archivos PMTiles de Buenos Aires, Santa Fe y Córdoba están presentes, sumando 630,313,330 bytes. El adaptador de red de la VM permanece desconectado.

La lectura y hash de todo el directorio instalado tardó aproximadamente 27 min 49 s en este disco virtual lento. Es observación de preparación/integridad, no benchmark de apertura GIS. No se usó ese tiempo para afirmar una regresión de producto.

## Staging diferencial 1.8.2+27

Se preparó un staging local separado, sin publicar ni modificar `eljerexd/Web-SuelosAR`:

`D:\SuelosAR-HyperV-QA\Evidence\ManualReleaseQA-20261117\Staging-1.8.2+27-QA`

Los archivos fueron transferidos al guest y sus hashes coinciden con los declarados. El paquete se generó desde el manifiesto QA de 1.8.1 y el candidato existente 1.8.2+27; no se recompiló el Setup ni la aplicación 1.8.2.

| Activo | Tamaño | SHA-256 |
|---|---:|---|
| ZIP diferencial 1.8.2+27 | 9,164,555 bytes | `9DD226754DD7A537FB2B67281F27F71E3702AA6045C7C991C9A7DCC063EC53E1` |
| Manifiesto diferencial 1.8.2+27 | 112,799 bytes | `72D2BDE40BB7EF17759D43FF19676E07A6565A353FF7BD9FB98FDF02DBC11063` |
| `latest.json` de staging | — | `1B866F344AA0A39223CB20231AA84384B55028B5FA165E1129E794A495F3FE47` |

La construcción informó: 0 archivos nuevos, 13 modificados, 0 eliminados, 419 sin cambio. El ZIP pasó la validación de CRC e inventario del generador.

El endpoint QA es `https://127.0.0.1:38443`, enlazado a loopback dentro de la VM. Un certificado QA autofirmado se instaló únicamente en el almacén de confianza LocalMachine del guest; huella `171D47A90DAE3E895D5353F2E1E60F57F32B03E1`, vence `2027-01-01T14:06:07Z`. No se modificó la red ni la seguridad del host. La tarea programada `SuelosAR-ManualReleaseQA-Staging-Server-20261117` mantiene el servidor activo. `/healthz` devolvió HTTP 200 con `fullSetupDownloadEnabled=false` y target `1.8.2+27`.

Se consultaron por HTTPS los metadatos y manifiesto (200), el ZIP (HEAD 200) y el Setup (HEAD 410 intencional). Una descarga directa de preflight del ZIP en PowerShell produjo 9,164,555 bytes y hash coincidente. Los logs no muestran una descarga de Setup ni ejecución del worker. Esta descarga fue una prueba del endpoint, **no** una descarga realizada por la UI SuelosAR.

### Cliente QA y límites de la verificación

Para que el cliente apunte al endpoint local se produjo una compilación QA de Windows desde el snapshot del candidato final. El Setup publicado de 1.8.1 no se alteró. Se sustituyó solamente `data/app.so` en la instalación de QA, conservando copia del AOT de producción y actualizando de forma atómica el manifiesto de QA para reflejar esa única diferencia.

Comando ejecutado, exit code 0 (188.95 s):

```text
flutter build windows --release --no-pub --dart-define=SUelosAR_MAPLIBRE_NATIVE=true --dart-define=SUelosAR_UPDATE_STAGING_BASE=https://127.0.0.1:38443 --dart-define=SUelosAR_UPDATE_REQUIRE_DIFFERENTIAL=true
```

Flutter 3.47.2 / Dart 3.13.2. Hubo una advertencia de NuGet/CMake, pero la compilación terminó correctamente. El snapshot fuente se identifica con SHA-256 `8E2889016936FBB80232C01D1F63801C4D2771593BD3833329FF3817C7A4B8AA`; AOT QA `app.so` SHA-256 `D57ADF5734665E0EB27814104BC20B63F052BF3AF73E75BB225EF373D5D666A3`, 12,698,504 bytes. El AOT de producción preservado es `493178069EC395D5D3E1A715914AD4B195CDECCF77F89959F9A13B7E041FD3E4`.

El Setup final de producción mantuvo SHA-256 `09BBC7F27FE0DBF900FA9428464521A7CF9FDDDA85CF5AEE1C2373929D913FA8`. La instalación ahora queda en modo **QA**, con ejecutable nativo y archivos del Setup final más el AOT QA. El manifiesto QA tiene hash `0614A87FCDE29E0A87367AF45A90E00B49AA9FF60C4B6ECB73261C8BFB3C465E`; 435/436 entradas coinciden con el inventario de producción y la única diferencia intencional es `data/app.so`, con el hash QA anterior. Versión/build reportados siguen en `1.8.1+26`.

Prueba enfocada ejecutada:

```text
flutter test --no-pub --dart-define=SUelosAR_UPDATE_STAGING_BASE=https://127.0.0.1:38443 --dart-define=SUelosAR_MAPLIBRE_NATIVE=true test/services/windows_update_staging_configuration_test.dart
```

Exit code 0; 1 test pasó. Prueba el enrutamiento/configuración del cliente y, con MockClient, que seleccione el manifiesto/paquete diferencial y compare el target. **No prueba la conexión viva desde la aplicación, la interfaz, UAC ni la invocación real del worker.** Un segundo comando dirigido al archivo de test equivocado (`windows_update_service_test.dart` con el nombre de prueba de staging) terminó con exit code 79: no encontró pruebas coincidentes y no ejecutó tests. Se conserva como error de selección, no como fallo del producto.

Por la instrucción de dejar la decisión de actualización al usuario, no se abrió la UI QA, no se presionó Actualizar, no se invocó el worker y no se inició UAC. Por lo tanto, el recorrido real de UI hasta la descarga/verificación/invocación queda pendiente y no se declara validado. La build QA tampoco se lanzó después de sustituir el AOT; su interacción visual deberá comprobarse manualmente.

## GIS y estado final de la VM

La VM está encendida (`Running`, funcionamiento normal), adaptador Ethernet desconectado y sesión de escritorio `SuelosARQA` activa en consola. SuelosAR está cerrada; se verificaron 0 procesos de aplicación y 0 procesos del worker. El staging responde HTTPS local y mantiene sus logs. Los 6 PMTiles offline están disponibles.

Se crearon estos accesos directos en el escritorio QA:

- `SuelosAR QA - Abrir.lnk` → `C:\Program Files\SuelosAR\suelosar.exe`
- `SuelosAR QA - Estado.lnk` → script `QA-STATUS.ps1` (SHA-256 `5659C85E6C82F3AA83C2AC03D4DB3E9C4A1DFD6B110FBB3F84860B197B25A2F7`)

Se preservó el log HTTP del staging en `C:\Users\Public\Documents\SuelosAR-ManualReleaseQA-20261117\Logs\staging-http.jsonl`. En el host, los logs de Setup, manifiestos, identidad QA, paquete y resultados están bajo `D:\SuelosAR-HyperV-QA\Evidence\ManualReleaseQA-20261117`; build QA y resultados del paquete están en `Candidates\1.8.1-Release-Candidate-Final-20261116-2348\Internal-QA` y en la carpeta de evidencia indicada.

**No se obtuvo captura visual de SuelosAR ni del diálogo Vulkan.** La evidencia de VMConnect solo muestra la pantalla inicial «Conectar a SuelosAR-Windows-QA»; no demuestra el contenido del escritorio ni la apariencia del GIS. No se afirma que se haya comprobado visualmente la detección de Vulkan, el fallback a FlutterMap, el aviso rediseñado, su persistencia, ni la carga/renderizado de mapas. La preparación deja los datos offline disponibles para que el usuario los pruebe manualmente.

Para acceder visualmente, el usuario debe pulsar **Conectar** en la ventana VMConnect que quedó abierta. Luego puede usar `SuelosAR QA - Abrir` para inspeccionar manualmente GIS en Buenos Aires, Santa Fe y Córdoba, y `SuelosAR QA - Estado` para consultar versión/manifiesto/staging/procesos. El acceso directo abre la build QA con endpoint local. No pulsar Actualizar ni continuar con el worker hasta completar la validación visual manual solicitada.

Espacio libre de D: al cierre: 93.64 GB. No se eliminaron candidatos, checkpoints, VHDX ni evidencia.

## Comandos/resultados relevantes

| Operación | Resultado |
|---|---|
| Inspección Git `rev-parse`, rama y `status --short --branch` | HEAD y `main` confirmados; status previo contenía múltiples cambios; preservados |
| Setup 1.8.0 silencioso en VM | Inno Setup: `Installation process succeeded`; versión instalada `1.8.0+25` |
| Setup 1.8.1 final sobre 1.8.0 | tarea de Setup resultado 0; Inno Setup: `Installation process succeeded`; versión instalada `1.8.1+26` |
| Primer arranque producción y generación manifiesto | completado; manifiesto real generado y 436/436 hashes cotejados |
| Build Windows QA staging | comando arriba; exit 0 |
| Generador diferencial | exit 0; 0 nuevos, 13 modificados, 0 eliminados, 419 iguales |
| Test `windows_update_staging_configuration_test.dart` | exit 0; 1 pasado |
| Test filtrado en archivo equivocado `windows_update_service_test.dart` | exit 79; ningún test coincidente, no ejecutó tests |
| Preflight HTTPS en guest | health 200, latest 200, manifiesto 200, ZIP HEAD/GET correctos; Setup 410 intencional |
| Invocación del actualizador/worker | no realizada por diseño |
| Suite completa, analyzer, GIS visual y Vulkan dialog | no ejecutados/no comprobados en esta sesión |

Un wrapper de instalación inicial falló por sintaxis de PowerShell antes de iniciar Setup; se corrigió el comando y luego se verificó el log final satisfactorio. Una verificación hash redundante del Setup en guest se interrumpió tras más de 7 minutos; no se usó como resultado. La copia ya había sido verificada en guest y la instalación se validó por hash del artefacto, metadatos y log de Inno. Un wrapper posterior de resumen HTTP tuvo un error de precedencia al construir JSON después de finalizar las solicitudes; se inspeccionaron de nuevo las respuestas y el log, sin repetir descarga ni workload.

## Archivos de evidencia principales

- Setup logs host: `D:\SuelosAR-HyperV-QA\Evidence\ManualReleaseQA-20261117\setup-1.8.0.log`, `setup-1.8.1-final.log`
- Manifiestos host: `installation-manifest-production-first-run.json`, `installation-manifest-qa-staging.json`
- Log staging guest: `C:\Users\Public\Documents\SuelosAR-ManualReleaseQA-20261117\Logs\staging-http.jsonl`
- Script de estado guest: `C:\Users\Public\Documents\SuelosAR-ManualReleaseQA-20261117\QA-STATUS.ps1`
- Build QA y resultado: `D:\SuelosAR-HyperV-QA\Candidates\1.8.1-Release-Candidate-Final-20261116-2348\Internal-QA\qa-staging-build-20261117.log` y `.result.txt`
- Paquete diferencial: `D:\SuelosAR-HyperV-QA\Evidence\ManualReleaseQA-20261117\Differential-Package-1.8.1QA-to-1.8.2+27`
- Servidor y staging QA: `D:\SuelosAR-HyperV-QA\Evidence\ManualReleaseQA-20261117\Staging-1.8.2+27-QA`
- Evidencia consolidada copiada del guest: `D:\SuelosAR-HyperV-QA\Evidence\ManualReleaseQA-20261117\GuestEvidence`

## Pendientes de validación del usuario

1. Conectar manualmente a VMConnect y abrir la aplicación desde el acceso QA.
2. Confirmar en pantalla el aviso Vulkan, el fallback FlutterMap, su confirmación persistente y la carga offline en Buenos Aires, Santa Fe y Córdoba. No hay capturas visuales válidas todavía.
3. En la UI, confirmar la detección de 1.8.2+27, que se muestra el paquete diferencial y que el cliente lo descarga/verifica y alcanza el flujo que solicita UAC/invoca worker. La build QA ya apunta al endpoint loopback; el preflight de servidor y el test con MockClient no sustituyen esa comprobación en vivo.
4. No ejecutar la aplicación del paquete ni aceptar la aplicación de la actualización si el objetivo es conservar la VM en 1.8.1 para observar antes de actualizar. Al pulsar Actualizar, la VM puede pasar a 1.8.2 y dejar de cumplir el estado preparado.
5. Si se desea probar luego el worker/instalación diferencial, crear/usar un checkpoint separado antes de esa acción; el checkpoint preparado de 1.8.1 se conserva para recuperación.

**No se publicó nada, no se hizo push, no se modificó el repositorio de distribución, no se lanzó el worker y no se cambió código de renderizado/producción.**

`ENTORNO PREPARADO — PENDIENTE VALIDACIÓN MANUAL DEL USUARIO`
