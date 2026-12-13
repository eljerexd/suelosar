# Diagnóstico: la build QA 1.8.1 no detecta 1.8.2+27

**Fecha:** 17 de noviembre de 2026  
**Veredicto:** `CAUSA IDENTIFICADA Y CORREGIDA`

## Alcance y preservación

Se diagnosticó el cliente que ya estaba ejecutándose en `SuelosAR-Windows-QA` y se corrigió la validación de URLs en el código fuente y su prueba de regresión. No se ejecutó Actualizar, no se descargó el ZIP diferencial para aplicarlo, no se invocó el worker, no se reinstaló ni se modificó la instalación de la VM. Tampoco se recompiló en esta tarea; el AOT instalado continúa siendo el QA anterior y todavía contiene el defecto hasta que se genere y valide un AOT nuevo por separado.

Repositorio usado: `C:\Users\jerem\suelosar`, rama `main`, HEAD `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`. Ya había cambios locales ajenos a esta tarea (incluido trabajo GIS/updater); se preservaron. No hubo cambio de rama, reset, clean, commit, push ni modificación del repositorio de distribución. En esta tarea se editaron dos archivos de código/test y se creó este informe.

## Cliente que estaba ejecutándose

- Proceso observado: una instancia, PID `7524`.
- Ejecutable: `C:\Program Files\SuelosAR\suelosar.exe`
- ProductVersion: `1.8.1+26`
- SHA-256 del ejecutable: `F8FDF86D58FE294A20B6540B4872AED477BE57960731C0D7F87CB704B6A1F1A6`
- SHA-256 de `data/app.so`: `D57ADF5734665E0EB27814104BC20B63F052BF3AF73E75BB225EF373D5D666A3`
- La identidad QA preservada vincula ese AOT con los defines `SUelosAR_MAPLIBRE_NATIVE=true`, `SUelosAR_UPDATE_STAGING_BASE=https://127.0.0.1:38443` y `SUelosAR_UPDATE_REQUIRE_DIFFERENTIAL=true`, y con el snapshot de fuente SHA-256 `8E2889016936FBB80232C01D1F63801C4D2771593BD3833329FF3817C7A4B8AA`. El AOT corresponde al cliente QA con endpoint staging; no es el AOT de producción.
- Manifiesto instalado: `C:\Users\SuelosARQA\AppData\Local\SuelosAR\Manifests\installation-manifest.json`, SHA-256 `0614A87FCDE29E0A87367AF45A90E00B49AA9FF60C4B6ECB73261C8BFB3C465E`, versión/build `1.8.1+26`, esquema 1, 436 entradas.

La identidad de build y los hashes demuestran que el binario activo es el QA esperado. El código fuente configura correctamente `latestReleaseEndpoint` a partir del define validado como HTTPS. El proceso consultó el endpoint QA: no era una instancia que estuviese consultando GitHub por una pérdida del define.

## Evidencia de búsqueda y staging

Log original del servidor, preservado dentro del guest:

`C:\Users\Public\Documents\SuelosAR-ManualReleaseQA-20261117\Logs\staging-http.jsonl`

SHA-256 al inspeccionarlo: `F0B4EDAAF670467C82489902843B02CA8AD2BF2FF08FB7D3E04434DD75B50956`.

Entre `2026-11-17T14:37:12.805Z` y `2026-11-17T14:38:14.365Z` aparecen **19 GET** a `/repos/eljerexd/Web-SuelosAR/releases/latest`; durante ese intervalo aparecen **0 solicitudes** al manifiesto diferencial. El servidor registra método/ruta/estado/tiempo, pero no identifica PID, usuario-agente o acción UI; no se proporcionó una hora exacta del clic. Por ello, el grupo de solicitudes coincide con la sesión viva de la app y con la búsqueda reportada, pero no se puede asignar individualmente cada GET a un clic manual frente a una comprobación automática. Las consultas `/healthz` se excluyeron del conteo de la app; una se hizo como diagnóstico.

El staging activo responde en `https://127.0.0.1:38443`; `/healthz` devolvió 200. El `latest.json` local tiene SHA-256 `1B866F344AA0A39223CB20231AA84384B55028B5FA165E1129E794A495F3FE47` y declara:

- `tag_name`: `v1.8.2+27`; `draft=false`; `prerelease=false`.
- `html_url`: `https://127.0.0.1:38443/eljerexd/Web-SuelosAR/releases/tag/v1.8.2+27`.
- Seis activos con URLs bajo `https://127.0.0.1:38443/eljerexd/Web-SuelosAR/releases/download/v1.8.2+27/`.
- Setup `SuelosAR-Setup-1.8.2+27.exe`, tamaño 701,104,121, digest declarado; staging responde 410 para el ejecutable completo a propósito.
- ZIP diferencial `SuelosAR-Differential-1.8.2+27-win-x64-maplibre-native.zip`, tamaño 9,164,555, SHA-256 `9DD226754DD7A537FB2B67281F27F71E3702AA6045C7C991C9A7DCC063EC53E1`.
- Manifiesto `SuelosAR-Differential-Manifest-1.8.2+27-win-x64-maplibre-native.json`, tamaño 112,799, SHA-256 `72D2BDE40BB7EF17759D43FF19676E07A6565A353FF7BD9FB98FDF02DBC11063`.

El manifiesto de destino declara schema 1, versión/build `1.8.2+27`, plataforma `windows-x64`, arquitectura `x64`, renderer `maplibre-native`, compatibilidad `suelosar-windows-x64-v1`, baseline mínimo `1.8.1+26`, y 432 archivos de destino. El paquete lista 13 archivos modificados. Estos valores coinciden con los campos que valida el cliente y con el manifiesto QA local. La descarga/hash del ZIP se había probado previamente en el preflight HTTP; no se repitió ni se descargó durante esta investigación.

## Causa raíz: dos validaciones de origen incompatibles con staging

La respuesta de `latest.json` llega al servicio normal desde el endpoint QA, pero el parser `_parseRelease` en `lib/services/windows_update_service_io.dart` solo aceptaba `html_url` con host `github.com` y ruta GitHub canónica. El staging usa su propio origen `127.0.0.1:38443` y una ruta de página `/$owner/$repo/releases/tag/$tag`. Por eso el parser devuelve `null` y `checkForUpdates()` produce `invalidRelease` antes de comparar SemVer/build o inspeccionar activos. La comparación `1.8.1+26 → 1.8.2+27` no era la causa.

La ruta de UI está conectada: `WindowsUpdateStatusIndicator._runManualCheck` llama a `controller.checkManually()`, que llama al servicio. Para una respuesta `invalidRelease`, el controller pasa al estado de error y el indicador presenta «No se pudo comprobar»; no la etiqueta «Aplicación actualizada». La pantalla no fue capturada durante el clic, así que esta última afirmación se deriva de la ruta fuente, no de una observación visual.

Había un segundo bloqueo consecutivo: `_matchesReleaseAsset` también exigía host `github.com`. Si se relajara solamente el parser de `html_url`, el propio Setup de 1.8.2+27 en URL local sería rechazado con «El nombre o URL del instalador no corresponde al release», antes de `_discoverDifferential`. La misma validación también habría rechazado las URLs locales del manifiesto y del ZIP. Esto concuerda con el log: no hay GET al manifiesto. El primer rechazo identificado por código y JSON es `html_url`; el bloqueo de activos habría aparecido inmediatamente después, por lo que ambos debían corregirse para que staging funcionara.

El test anterior no modelaba la respuesta real: entregaba `html_url` y URLs de activos de `github.com`, que el servicio aceptaba y luego reescribía al host staging. El JSON real del servidor ya trae URLs locales, así que ese test pasaba sin cubrir estas dos condiciones.

## Cambio mínimo preparado

1. En `lib/services/windows_update_service_io.dart`, `_parseRelease` acepta la página de release GitHub existente o la página staging solo cuando coincide exactamente el origen HTTPS configurado y la ruta esperada del mismo repositorio/tag. `_matchesReleaseAsset` conserva GitHub para producción y acepta además únicamente el origen configurado (mismo esquema, host y puerto), con la ruta/repositorio/tag/nombre que ya exigía.
2. En `test/services/windows_update_staging_configuration_test.dart`, la prueba ahora construye tanto `html_url` como las URLs de activos en el origen de staging cuando se ejecuta con los defines QA. Con el modo normal sin define, conserva los URLs GitHub. Comprueba que la búsqueda encuentra la versión y selecciona el ZIP diferencial sin descargarlo.

La configuración pública de GitHub y la selección de producción no se cambiaron. El Setup de producción conserva SHA-256 `09BBC7F27FE0DBF900FA9428464521A7CF9FDDDA85CF5AEE1C2373929D913FA8`. No se tocó ningún archivo de staging ni endpoint público.

## Validación realizada

| Comando | Resultado |
|---|---|
| `flutter test --no-pub --dart-define=SUelosAR_UPDATE_STAGING_BASE=https://127.0.0.1:38443 --dart-define=SUelosAR_MAPLIBRE_NATIVE=true test/services/windows_update_staging_configuration_test.dart` | Exit 0; 1/1 pasó con origen local en `html_url` y activos; verifica que se descubre el ZIP sin hacer GET del paquete |
| `flutter test --no-pub test/services/windows_update_service_test.dart` | Exit 0; 62/62 pasaron, incluidos rechazos de URLs/repositorios inválidos y comparación de versiones/build existente |
| `dart format --output=none --set-exit-if-changed lib/services/windows_update_service_io.dart test/services/windows_update_staging_configuration_test.dart` | Exit 0; 0 archivos necesitaban formato |
| `dart analyze lib/services/windows_update_service_io.dart test/services/windows_update_staging_configuration_test.dart` | Exit 0; no issues found |
| `git diff --check -- lib/services/windows_update_service_io.dart test/services/windows_update_staging_configuration_test.dart` | Exit 0 |

No se corrió la suite completa, no se recompiló el AOT y no se generó un artefacto QA nuevo. No hay hash de AOT corregido porque todavía no se construyó.

## Siguiente validación necesaria y límites

La corrección está aplicada y los tests enfocados pasan. Sin embargo, la aplicación abierta en la VM aún ejecuta el AOT anterior con hash `D57ADF...D666A3`; por tanto, **todavía no debe esperarse que la UI actual detecte el release**. Para validar el arreglo en pantalla hace falta, en otro paso, compilar un AOT QA separado desde este código con los mismos defines, verificar su SHA/identidad y sustituir solo `data/app.so` de QA tras preservar el anterior y actualizar el manifiesto local de QA. Después, una búsqueda manual debe producir GET a `latest.json` y al manifiesto y mostrar 1.8.2+27. Ese paso no se hizo porque esta tarea prohíbe recompilar y cambiar la instalación.

En esta tarea no se descargó el ZIP, no se invocó el worker ni se aplicó una actualización. La VM y la instalación permanecen como estaban. El log de staging sigue preservado; los diagnósticos solo añadieron una solicitud de salud `/healthz`, separada de las solicitudes de release indicadas arriba.

`CAUSA IDENTIFICADA Y CORREGIDA`
