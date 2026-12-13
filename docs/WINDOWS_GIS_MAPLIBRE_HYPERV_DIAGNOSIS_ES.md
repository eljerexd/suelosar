# Diagnóstico del GIS MapLibre en Hyper-V tras la actualización diferencial

**Fecha:** 16/11/2026
**Tipo:** investigación de solo lectura; sin reproducción de la pantalla GIS.

## Veredicto

**CAUSA PROBABLE — incompatibilidad o falta de backend Vulkan utilizable en la VM Hyper-V.**

La evidencia apunta al entorno gráfico, no a los PMTiles ni a una diferencia de los archivos GIS entre `1.8.1+26` y `1.8.2+27`. No es una causa confirmada porque no se conservó un error Flutter/MapLibre de la ejecución posterior a la actualización ni se pudo consultar un `vulkaninfo` que enumere directamente los dispositivos físicos. La confirmación debe obtenerse de un log de inicialización del renderer en una próxima sesión autorizada, sin cambiar el estado actual.

## Síntoma observado y alcance

El síntoma comunicado por el usuario es: **la actualización terminó y el resto de la aplicación funciona, pero el GIS no carga**. No se informó si la vista queda blanca, muestra un spinner, se cierra o presenta un mensaje; no hay captura visual posterior al update. No se abrió ni cerró la aplicación durante esta investigación.

La auditoría previa sitúa la instalación en `1.8.2+27`, con el journal diferencial `committed`, el arranque de destino confirmado indirectamente por el flujo del broker y los 432 archivos administrados verificados. El último sondeo de solo lectura no encontró un proceso `suelosar.exe`; no se inició uno.

## Estado protegido

- Repositorio consultado: `C:\Users\jerem\suelosar`; rama `main`; HEAD `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`.
- El árbol ya tenía numerosos cambios modificados y no rastreados, incluidos GIS, MapLibre, Córdoba, el actualizador y evidencia. Se preservaron.
- `docs/WINDOWS_GIS_MAPLIBRE_HYPERV_DIAGNOSIS_ES.md` no existía antes de esta tarea.
- VM `SuelosAR-Windows-QA`: `Running`, estado normal, generación 2; configuración, checkpoints y Smart Paging continúan en `D:\SuelosAR-HyperV-QA`. Adaptador de vídeo virtual configurado en 1920×1200. No se asignó GPU partition adapter (`Get-VMGpuPartitionAdapter` no devolvió adaptadores).
- No se restauraron checkpoints, no se instaló ni ejecutó nada, no se modificó la VM, el instalador, el journal ni los archivos administrados. El único archivo nuevo de este trabajo es este informe.

## Versiones, artefactos e integridad

| Elemento | Evidencia |
|---|---|
| Ejecutable instalado | `C:\Program Files\SuelosAR\suelosar.exe`, versión `1.8.2+27`, SHA-256 `958E9608E4C21FC8FA869D259FC37B4820FC98D4534A2F1FA86A0004DFF8F861` |
| Manifiesto instalado | `%LOCALAPPDATA%\SuelosAR\Manifests\installation-manifest.json`, versión/build `1.8.2`/`27`, renderer `maplibre-native`, esquema `1`, SHA-256 `6895AAA240EBD6F3D4C2418C127AFB3FB2325D217E14EA2C4D00395FE5189C82` |
| Instalación administrada | `432/432` archivos coinciden con tamaño y SHA-256 del manifiesto; cero faltantes o discrepancias |
| Snapshot fuente 1.8.2+27 | `D:\SuelosAR-HyperV-QA\BuildSources\1.8.2+27-source-snapshot-20261116`; manifiesto `D:\SuelosAR-HyperV-QA\Evidence\FinalVerification-20261116-01\source-snapshot-sha256-manifest.csv`, SHA-256 `C6648CC6E02100BEC98C2ACE4570947B9E09CE17F4800764B1D07DD8192C794F` |
| Fuente QA 1.8.1+26 | `D:\SuelosAR-HyperV-QA\BuildSources\1.8.1+26-differential-transition-QA-20261116`; manifiesto `D:\SuelosAR-HyperV-QA\Evidence\ManualDifferentialTest-20261116\qa-transition-source-snapshot-sha256.csv` |

El cotejo de ambos manifiestos fuente encontró **132 rutas relevantes** bajo `lib/gis/`, `assets/maps/`, `assets/data/`, `windows/`, además de `pubspec.yaml` y `pubspec.lock`: **132 hashes iguales, 0 cambiados, 0 ausentes**. Esto reduce la probabilidad de una regresión en esos archivos entre los snapshots; no demuestra identidad de todos los bytes del ejecutable ni excluye diferencias de configuración de ejecución.

Las versiones resueltas por el lockfile inspeccionado son `maplibre 0.4.0-pre.1`, `maplibre_native 0.4.0-pre.1`, `maplibre_native_ffi 0.202610.3` y `pmtiles 2.0.0`.

## Estado del renderer y ruta de inicialización

El candidato y el manifiesto de instalación seleccionan `maplibre-native` en Windows. El plugin y sus dependencias se encuentran en el inventario validado; entre los archivos empaquetados figuran:

- `maplibre_native_plugin.dll` — 81.920 bytes, SHA-256 `980445efaf28c589e232393ccc48b4c10f6269f98799abcb046f730eb4a214e8`.
- `maplibre-native-c.dll` — 15.877.120 bytes, SHA-256 `e94ab39919489692b1e17c5616a0034a7000264e2df85b6b0d62208fa1797373`.
- `flutter_windows.dll` — 21.274.112 bytes, SHA-256 `58aacd64492877c08a4b9566d2d9bd53cd475d31eb8d42b34f2a035e64a326e2`.

La presencia e integridad del inventario no demuestra que las DLL hayan cargado en la sesión fallida. No hay un log posterior al update con un error de `LoadLibrary`, ABI o dependencia faltante; tampoco se hizo inspección dinámica del módulo cargado.

Ruta examinada en la versión resuelta de `maplibre_native` (`C:\Users\jerem\AppData\Local\Pub\Cache\hosted\pub.dev\maplibre_native-0.4.0-pre.1`):

1. `lib/src/map_renderer.dart`, `_createTarget`, elige `createDesktopTarget` para Windows y `_createTarget` se ejecuta al inicio de `MapRenderer.create`.
2. `lib/src/desktop/desktop_target.dart`, `createDesktopTarget`, llama primero a `_context()`, que invoca `DesktopPlugin.vulkanContext()`; después intenta crear la textura GPU compartida.
3. El fallback a textura de píxeles y lectura de CPU solo se usa cuando no se puede compartir la textura GPU. **No evita la creación del contexto Vulkan previo.**
4. `lib/src/desktop/desktop_plugin.dart`, `vulkanContext`, transforma un fallo de la API nativa en `StateError`.
5. `desktop/vulkan_device.cpp` carga `vulkan-1.dll`, crea una instancia y enumera dispositivos Vulkan; sus errores explícitos incluyen “No Vulkan physical device is available” y “No Vulkan physical device accepted a graphics device”.
6. `lib/src/maplibre_native_view.dart` captura el error de creación con `FlutterError.reportError`. Mientras no hay renderer devuelve `SizedBox.expand`, compatible con una vista vacía; esa ruta podría producir el síntoma, pero no se ha observado ese error en la ejecución actual.

`windows/CMakeLists.txt` compila el plugin Windows enlazando `d3d11` y `dxgi`; la ruta de renderer examinada usa además Vulkan para sus sesiones de escritorio. La incompatibilidad con Hyper-V es, por ello, técnicamente plausible incluso si el loader DLL está presente.

## Evidencia gráfica del invitado

Sondeo de solo lectura mediante PowerShell Direct, sin abrir SuelosAR:

- Adaptador detectado: `Microsoft Hyper-V Video`, driver `10.0.26100.1150`, estado PnP `OK`.
- `C:\Windows\System32\vulkan-1.dll` existe, versión `1.3.300.0`.
- No existe la clave global `HKLM\SOFTWARE\Khronos\Vulkan\Drivers` ni su ubicación WOW6432Node.
- No se encontraron propiedades `VulkanDriverName`/`VulkanDriverNameWow` en las claves consultadas de adaptadores Display/Software Component; los adaptadores enumerados son Microsoft Hyper-V Video y Microsoft Remote Display Adapter.
- No se hallaron manifiestos `*vulkan*.json` en `System32` ni en la raíz de `DriverStore\FileRepository`; `Get-AppxPackage -AllUsers` no devolvió un paquete de compatibilidad OpenGL/Vulkan.
- No se halló `vulkaninfo.exe`; no se enumeró directamente ningún dispositivo físico Vulkan.
- `VK_DRIVER_FILES` y `VK_ICD_FILENAMES` están vacías a nivel de máquina y usuario.
- No hay proceso `suelosar.exe` activo en el último sondeo.

La documentación oficial del loader indica que Windows descubre ICD Vulkan mediante valores PnP vinculados a adaptadores/componentes, las claves de drivers Khronos y paquetes MSIX conocidos. Las ubicaciones consultadas no mostraron una ruta de ICD. La ausencia de manifiesto/registro, junto con el adaptador Hyper-V sintético y la ausencia de GPU partition adapter, es evidencia fuerte de que no se ofrece un ICD utilizable al invitado, pero no equivale a una llamada de enumeración Vulkan ejecutada dentro de SuelosAR.

Como antecedente, el log de primer arranque de **1.8.1+26** en la misma VM —ejecutado en sesión no interactiva— contiene fallos previos del subsistema gráfico: `SwapChain11` (`HRESULT 0x887A0022`), `Device lost`, `EGL Context Lost (12302)`, Impeller no pudo determinar GL y `Failed to create platform view rendering surface`. Ese log precede al update y no prueba la causa del fallo reportado para 1.8.2; sí muestra que la VM ya tenía dificultades gráficas.

## Recursos cartográficos, rutas y carga

Los tres PMTiles instalados se cotejaron contra el snapshot final y el manifiesto de la instalación. Para cada archivo coinciden ruta relativa, tamaño y SHA-256:

| Provincia | Ruta instalada | Bytes | SHA-256 |
|---|---|---:|---|
| Buenos Aires | `C:\Program Files\SuelosAR\data\buenos_aires_pmtiles\soil_polygons.pmtiles` | 171.770.615 | `06f4bc06806b99b16665abe2370611bd0e6eb33faad229ebe9f90c8ab90a7fbf` |
| Santa Fe | `C:\Program Files\SuelosAR\data\santa_fe_pmtiles\santa_fe_soil_polygons.pmtiles` | 65.985.455 | `096a35aa2921ec2ca8fed5e59c6af6b42f3171df73f8aa6777cbfba2f221d95d` |
| Córdoba | `C:\Program Files\SuelosAR\data\cordoba_pmtiles\cordoba_soil_polygons.pmtiles` | 77.400.595 | `c819fe856b84326be7d6df76cb64a10ab6c6dc62e0a9c4b3808c98540f1d1c08` |

Validación estructural de solo lectura ya preservada en `D:\SuelosAR-HyperV-QA\Evidence\ManualDifferentialAudit-20261116-171427\GISDiagnostics\pmtiles_readonly_check.log` (exit `0`): para los tres PMTiles v3 se leyeron header, root, metadata, y se leyó/descomprimió una tesela de muestra; la metadata contiene `soil_polygons` en zooms 4–14. Esto descarta corrupción obvia en archivos y lecturas de muestra, no comprueba todas las teselas.

El código de entrega obtiene la carpeta ejecutable con `File(Platform.resolvedExecutable).parent` y compone `data\...`; el instalador/manifiesto muestran los archivos en esas rutas. `MapLibreEngine._installSoilSourcesNow` abre el archivo con `PmTilesArchive.fromFile` y publica teselas mediante un servidor HTTP loopback para MapLibre. No hay logs de esa ejecución que revelen si llegó a abrir los tres archivos, instalar fuentes/capas o recibir peticiones de teselas. Estilos o errores de runtime posteriores a la inicialización no quedan descartados.

## Logs y errores

- No se preservó log de Flutter/Dart/MapLibre correspondiente a la interacción del usuario posterior a la actualización; el flujo normal de la vista reporta errores de creación a `FlutterError`, pero no hay un log persistente de esa salida.
- El plugin imprime mensajes de eventos de carga/renderizado de mapa en `debugPrint`; no hay salida posterior al update disponible para comprobar esos eventos.
- El log histórico `D:\SuelosAR-HyperV-QA\Evidence\ManualDifferentialAudit-20261116-171427\ManualLogs\qa-first-start.stderr.log` corresponde al primer inicio de la versión anterior y contiene los errores gráficos descritos.
- No se realizó reproducción ni se capturó pantalla, crash dump o evento Application Error en esta tarea.

## Hechos, inferencias y límites

### Hechos comprobados

- El usuario reportó que falla solamente GIS y que el resto de la app funciona.
- La actualización `1.8.1+26 → 1.8.2+27` quedó `committed`; el inventario administrado y el ejecutable coinciden con sus hashes.
- 132 rutas de GIS, datos, Windows y dependencias declaradas son idénticas entre los snapshots fuente QA de origen y destino.
- PMTiles están presentes, coinciden por hash y pasan la lectura estructural/de tesela muestreada.
- Se distribuye el plugin MapLibre nativo y su DLL C API.
- El invitado presenta `Microsoft Hyper-V Video`; el loader Vulkan está presente, pero las ubicaciones de ICD consultadas no anuncian controlador Vulkan. Hay fallos gráficos históricos en esa VM.
- La versión inspeccionada de MapLibre crea contexto Vulkan antes de su fallback de textura CPU.

### Causa probable

La VM no expone un dispositivo/controlador Vulkan utilizable al renderer MapLibre. La inicialización del contexto puede lanzar una excepción; `MapLibreNativeView` la reporta y deja un contenedor vacío. Esta explicación concuerda con el adaptador virtual, la falta de rutas ICD y los errores de superficie/contexto previos. El disco HDD puede alargar el inicio o lectura de recursos, pero la evidencia disponible no lo señala como causa primaria: hay un posible fallo de inicialización gráfica anterior a la lectura de teselas.

### No establecido / no descartado

- No está confirmado que `vkEnumeratePhysicalDevices` devolviera cero durante el intento del usuario.
- No se dispone del `FlutterError` de 1.8.2 ni de la salida de MapLibre durante la apertura GIS.
- No se verificó en vivo la carga efectiva de las DLL ni se hizo análisis completo de dependencias PE.
- No se recorrieron todas las teselas PMTiles; solo una muestra por provincia.
- No está demostrado que el mismo binario funcione en Windows físico; esta investigación no realizó comparación con hardware físico.
- No se sabe si, además del posible bloqueo Vulkan, hay un error posterior de fuente/estilo/servidor loopback.

## Siguiente paso mínimo para confirmar

En una sesión futura autorizada, obtener una sola captura de diagnóstico al abrir GIS en la instalación intacta: preservar primero el estado/log actual; registrar la salida Flutter completa y el error `FlutterError`/MapLibre; y ejecutar una enumeración Vulkan de solo lectura (`vulkaninfo --summary`, solo si está disponible, sin instalar herramientas) para comprobar cantidad/nombre de dispositivos e ICD. No abrir otra prueba de actualización ni modificar drivers/configuración. Si el renderer informa “No Vulkan physical device is available” o equivalente, quedará confirmada la hipótesis; si crea sesión Vulkan, la investigación debe avanzar a las rutas de PMTiles, servidor loopback y errores de estilo observados en ese mismo log.

## Comandos y códigos de salida relevantes

Todos los sondeos descritos fueron de lectura. No hubo build, prueba Flutter, ADB, instalación, actualización, worker, rollback ni cambio de VM.

| Operación | Resultado |
|---|---|
| Lectura del informe QA previo, manifiestos, `target-verify.tsv`, logs y PMTiles diagnostic log | Exit `0` para las lecturas usadas; una ruta inicialmente asumida para `qa-first-start.stderr.log` no existía (PowerShell informó “Cannot find path”); se localizó y leyó la copia preservada en `ManualLogs` (exit `0`). |
| Comparación de hashes de snapshots `1.8.1+26` / `1.8.2+27` | Exit `0`; `132` relevantes, `132` iguales, `0` cambiados, `0` faltantes. |
| `Get-VM`, `Get-VMVideo`, `Get-VMGpuPartitionAdapter` para `SuelosAR-Windows-QA` | Exit `0`; VM Running, adaptador virtual 1920×1200, ningún GPU partition adapter asignado. |
| PowerShell Direct: video, loader/ICD, entorno Vulkan, proceso SuelosAR | Exit `0`; Microsoft Hyper-V Video, loader 1.3.300, sin ICD en las ubicaciones consultadas, variables Vulkan vacías y sin proceso SuelosAR. |
| PMTiles read-only checker existente | Exit `0`; tres archivos, `header+root+metadata+tile-read+decompression PASS`; salida preservada en `GISDiagnostics\pmtiles_readonly_check.log`. |
| Inspección de la dependencia resuelta y código GIS | Lectura local; MapLibre usa contexto Vulkan en escritorio y el widget reporta el error de creación. |
| Lectura de stderr histórico 1.8.1 | Exit `0`; evidencia de fallos gráficos preexistentes, ejecución en sesión no interactiva. |

Comandos de host usados para estado Hyper-V:

```powershell
Get-VM -Name 'SuelosAR-Windows-QA'
Get-VMVideo -VMName 'SuelosAR-Windows-QA'
Get-VMGpuPartitionAdapter -VMName 'SuelosAR-Windows-QA'
```

Consulta del invitado (la contraseña no se imprimió ni se registró):

```powershell
$credential = Import-Clixml 'D:\SuelosAR-HyperV-QA\Credentials\guest-credential.xml'
$session = New-PSSession -VMName 'SuelosAR-Windows-QA' -Credential $credential
Invoke-Command -Session $session -ScriptBlock {
  Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion, PNPDeviceID
  Test-Path 'C:\Windows\System32\vulkan-1.dll'
  Get-Item 'C:\Windows\System32\vulkan-1.dll' -ErrorAction SilentlyContinue
  Test-Path 'HKLM:\SOFTWARE\Khronos\Vulkan\Drivers'
  Test-Path 'HKLM:\SOFTWARE\WOW6432Node\Khronos\Vulkan\Drivers'
  Get-Command vulkaninfo.exe -ErrorAction SilentlyContinue
  Get-Process suelosar -ErrorAction SilentlyContinue
}
Remove-PSSession $session
```

La comparación de snapshots importó ambos CSV de hashes, normalizó `\` a `/` y contó coincidencias/cambios/faltantes para `lib/gis/`, `assets/maps/`, `assets/data/`, `windows/`, `pubspec.yaml` y `pubspec.lock`. El chequeo PMTiles no se volvió a ejecutar: se reutilizó su script y log preservados.

Documentación primaria sobre descubrimiento de drivers Windows por el loader Vulkan: [Khronos Vulkan Loader — Driver Discovery on Windows](https://github.com/KhronosGroup/Vulkan-Loader/blob/main/docs/LoaderDriverInterface.md).

## Archivos y estado final

Se creó únicamente este documento nuevo: `docs/WINDOWS_GIS_MAPLIBRE_HYPERV_DIAGNOSIS_ES.md`. No se modificaron código, configuración, dependencias, recursos GIS, instalación, VM, checkpoints, actualizador, journal ni datos del usuario. El repositorio ya tenía modificaciones y archivos no rastreados antes de la auditoría; se preservaron sin limpiar ni revertir.

**Conclusión: CAUSA PROBABLE — backend Vulkan no disponible o no compatible en Hyper-V; falta el error runtime de la sesión GIS 1.8.2+27 para confirmación definitiva.**
