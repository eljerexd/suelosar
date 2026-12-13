# Captura del error runtime de GIS en Hyper-V

**Fecha:** 16/11/2026
**Alcance:** preparar una captura fiel de `1.8.2+27`; no se abrió el GIS en esta tarea.

## Estado final

**ERROR NO REPRODUCIDO — SE REQUIERE SESIÓN INTERACTIVA**

El invitado sí informa una sesión de escritorio activa (`SuelosARQA`, sesión `console`, ID 2), pero la ventana VMConnect del anfitrión está en un nivel de integridad superior al helper de Computer Use. El helper devolvió: “Accessibility is limited because the target window has higher Windows integrity than the Computer Use helper.” No intenté sortear esa restricción ni simulé una interacción mediante PowerShell Direct. Por eso no hay todavía un error runtime capturado de Flutter, MapLibre o Vulkan.

La nueva captura está preparada para que el usuario abra GIS manualmente dentro de esa sesión, usando el ejecutable instalado exacto. No se cambió el ejecutable instalado ni se compiló otra versión.

## Preservación del estado

- VM `SuelosAR-Windows-QA`: `Running`, funcionamiento normal, generación 2. No se inició, detuvo, reinició ni restauró.
- Instalación comprobada: `C:\Program Files\SuelosAR\suelosar.exe`, `1.8.2+27`, SHA-256 `958E9608E4C21FC8FA869D259FC37B4820FC98D4534A2F1FA86A0004DFF8F861`.
- El manifiesto local está presente. La auditoría anterior comprobó los 432 archivos administrados y el journal `committed`; no se escribieron ni leyeron de nuevo esos archivos durante esta tarea.
- Se conservan todos los checkpoints existentes. Para preservar también el estado actual post-actualización antes de una eventual reproducción manual, se creó un checkpoint Standard adicional:
  - Nombre: `SuelosAR-Windows-QA-PreGIS-Diagnostic-20261116`
  - ID: `ebe9dc4e-8c4a-4e72-92b1-282861059844`
  - Creado: 16/11/2026 18:10:15 (hora local)
- No se ejecutó el actualizador, worker ni rollback. No se ejecutó limpieza y no se tocó el journal, backups ni carpeta de transacción.

## Estado de logs y sesión

La inspección remota de `%LOCALAPPDATA%\SuelosAR` mostró el manifiesto y archivos de `Updates\suelosar-update-3825a692`, pero ningún log persistente de GIS/Flutter/MapLibre. El proceso `suelosar.exe` no estaba activo. La sesión de usuario aparecía activa:

```text
NOMBRE USUARIO  NOMBRE SESIÓN  ID  ESTADO
suelosarqa      console        2   Activo
```

`vulkaninfo.exe` no está instalado. De acuerdo con el pedido, no se instaló ni descargó.

El `lib/main.dart` del snapshot de la versión no reemplaza `FlutterError.onError` ni `PlatformDispatcher.onError`. En el Flutter SDK local, el handler predeterminado `FlutterError.onError` apunta a `presentError`, que usa `dumpErrorToConsole`/`debugPrint`. Por eso la primera captura más fiel al binario instalado es redirigir sus flujos estándar en la misma sesión interactiva; la excepción sigue su presentación normal y no se suprime. La metadata JSON del lanzador registra inicio, observación manual del fallo y fin en UTC. La redirección puede no capturar mensajes que solo usen `OutputDebugString`.

Las comprobaciones Vulkan previas siguen siendo la evidencia ambiental, no una reproducción: DLL loader `1.3.300.0` presente; sin manifiestos/registro ICD en las ubicaciones consultadas; adaptador `Microsoft Hyper-V Video`, driver `10.0.26100.1150`; sin GPU partition adapter asignado; variables `VK_DRIVER_FILES`/`VK_ICD_FILENAMES` vacías. No se invocó `vkEnumeratePhysicalDevices` en el proceso actual, así que aún no se conoce el resultado ni el nombre/cantidad de dispositivos Vulkan.

El antecedente preservado de primer arranque 1.8.1+26 contiene errores de `SwapChain11`, `Device lost`, `EGL Context Lost`, Impeller sin versión GL y fallo al crear la superficie de Platform View. Es anterior a 1.8.2 y fue capturado en sesión no interactiva; no cuenta como el error runtime actual.

## Captura preparada

Se preparó un lanzador PowerShell **externo a la instalación** que verifica usuario/sesión, versión y SHA-256 del ejecutable; rechaza si SuelosAR ya está abierto; y luego inicia el Release instalado dentro de la sesión de escritorio, redirigiendo stdout/stderr a archivos nuevos. No captura credenciales ni altera el comportamiento de error. No cierra la aplicación por cuenta propia y no borra archivos.

| Copia | Ruta |
|---|---|
| Evidencia anfitrión | `D:\SuelosAR-HyperV-QA\Evidence\RuntimeGISCapture-20261116-01\Capture-Installed-SuelosAR-GIS.ps1` |
| Copia visible en el invitado | `C:\Users\SuelosARQA\Desktop\SuelosAR-GIS-Diagnostic-20261116\Capture-Installed-SuelosAR-GIS.ps1` |
| SHA-256 de ambas copias | `2289F616D5DDEEA864028FEFE37795FA7838DCAD1C495E92D1C820884ADC4D58` |

El parseo de PowerShell del script dio **0 errores** (exit `0`); copia y verificación SHA-256 entre anfitrión e invitado dieron exit `0`. No se ejecutó el script ni la aplicación. Al terminar, `capture.json` contiene las marcas UTC de inicio/fin, usuario/sesión, PID, exit code, rutas, tamaños y hashes de ambas salidas, y la hora UTC en que el usuario confirmó visualmente el fallo.

Al ejecutarlo en la sesión interactiva crea una carpeta nueva `run-<UTC>` al lado del script con `capture.json`, `stdout.raw.log` y `stderr.raw.log`. El wrapper mantiene los flujos originales en archivos crudos; la excepción, si Flutter la imprime a stdout/stderr, sigue su flujo normal. Puede no capturar mensajes escritos exclusivamente con `OutputDebugString`; en ese caso hará falta una build diagnóstica separada con un handler de archivo. No se afirma que la redirección por sí sola ya haya capturado FlutterError.

## Resultado runtime actual

No disponible: no se reprodujo la apertura GIS. En consecuencia, en esta tarea:

- No se vio `FlutterError` ni stack trace de `MapRenderer.create`.
- No se capturó `DesktopPlugin.vulkanContext`, `vkCreateInstance`, `vkEnumeratePhysicalDevices`, selección del dispositivo, ni creación de superficie/textura.
- No se observó si MapLibre llegó a `PmTilesArchive.fromFile`, instaló fuentes/capas, inició el servidor loopback o solicitó teselas.
- No hay primera operación fallida observada y no hay causa runtime confirmada.

El análisis previo del código de `maplibre_native 0.4.0-pre.1` sí indica que el renderer de escritorio intenta crear el contexto Vulkan antes del fallback de textura CPU. Es una hipótesis fuerte, pero no reemplaza el error real que pide esta tarea. Si el contexto se crea, la captura nueva debe permitir seguir con errores Flutter/MapLibre y luego revisar PMTiles/loopback/estilo según el primer evento.

## Acción manual exacta requerida

Dentro de la sesión de la VM (`SuelosARQA`):

1. Abrí el Explorador y ejecutá `C:\Users\SuelosARQA\Desktop\SuelosAR-GIS-Diagnostic-20261116\Capture-Installed-SuelosAR-GIS.ps1` con PowerShell. El script valida que va a iniciar el ejecutable instalado de `1.8.2+27` con el hash esperado.
2. En SuelosAR, abrí **GIS una sola vez**. No abras el actualizador. Esperá a que aparezca el fallo y anotá si la vista queda en blanco, cargando, muestra error o se cierra.
3. Volvé a la consola PowerShell, presioná Enter en el primer aviso para registrar que el error fue observado; esto no cierra la aplicación.
4. Cerrá SuelosAR normalmente desde su ventana y presioná Enter en el segundo aviso. No mates el proceso desde el Administrador de tareas.
5. Conservá la carpeta `run-<UTC>` completa. No la edites ni la envíes por correo/chat; contiene logs crudos. Si no hay error relevante en stdout/stderr, informá eso y se preparará una build diagnóstica aislada con registro de `FlutterError` a archivo.

Si la política de PowerShell bloquea el script, no cambies la política ni uses bypass: conservá el mensaje y detenete.

## Comandos y códigos de salida

| Operación | Resultado |
|---|---|
| `Get-VM` y listado `Get-VMSnapshot` de `SuelosAR-Windows-QA` | Exit `0`; VM Running y checkpoints inventariados. |
| PowerShell Direct para identidad de instalación, hash, proceso, sesión `quser`, manifiesto y listado de archivos del perfil | Exit `0`; versión/hash esperados, sesión console activa, no había proceso de SuelosAR ni log GIS persistente. |
| Lectura de `vulkaninfo.exe` | No encontrado; no se intentó ejecutar ni instalar. |
| Observación de ventana VMConnect | Helper devolvió limitación de integridad elevada; no se intentó elevar, automatizar autenticación ni usar otro mecanismo de bypass. |
| `Checkpoint-VM -Name SuelosAR-Windows-QA -SnapshotName SuelosAR-Windows-QA-PreGIS-Diagnostic-20261116` | Exit `0`; checkpoint nuevo verificado por nombre/ID; VM permaneció Running. |
| `Parser::ParseFile` sobre `Capture-Installed-SuelosAR-GIS.ps1` | Exit `0`; cero errores de sintaxis. |
| `Copy-Item -ToSession` del lanzador + comparación SHA-256 de origen/destino | Exit `0`; ambos SHA-256 coinciden. |
| Lanzamiento de la app, build, instalación, actualización, rollback, worker o prueba Vulkan | No ejecutados. |

## Archivos creados y limitaciones

- `D:\SuelosAR-HyperV-QA\Evidence\RuntimeGISCapture-20261116-01\Capture-Installed-SuelosAR-GIS.ps1` (copia de evidencia del lanzador).
- `C:\Users\SuelosARQA\Desktop\SuelosAR-GIS-Diagnostic-20261116\Capture-Installed-SuelosAR-GIS.ps1` (copia para iniciar manualmente en el invitado).
- `C:\Users\jerem\suelosar\docs\WINDOWS_GIS_MAPLIBRE_RUNTIME_ERROR_ES.md` (este informe).
- Checkpoint `SuelosAR-Windows-QA-PreGIS-Diagnostic-20261116` para preservar el estado actual.

No se modificó código de producción, la instalación `1.8.2+27`, DLL, PMTiles, manifiesto, archivos administrados, journal ni backups. No hubo build ni test. El bloqueo restante es operativo: la herramienta visual no puede inspeccionar/operar la ventana VMConnect de mayor integridad. El usuario debe realizar la apertura manual y conservar la captura antes de que se pueda identificar el primer error runtime.

**ERROR NO REPRODUCIDO — SE REQUIERE SESIÓN INTERACTIVA**
