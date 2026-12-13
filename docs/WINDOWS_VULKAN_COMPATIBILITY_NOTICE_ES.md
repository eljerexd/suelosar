# Aviso de compatibilidad Vulkan en Windows

**Fecha:** 16/11/2026
**Versión del candidato:** 1.8.2+27
**Resultado:** aviso implementado; inspección visual Hyper-V pendiente.

## Comportamiento

El aviso está ligado al resultado real de la selección inicial. En Windows solo se considera cuando `GisRendererSelector` falla al crear el contexto Vulkan y selecciona FlutterMap por esa excepción. No se activa por fallas posteriores de MapLibre que no sean esa comprobación. Android no invoca esta ruta.

La pantalla espera a que FlutterMap, el repositorio offline y la primera carga de teselas visibles estén listos (`gis-ready`). Si el fallback falla y GIS termina en estado de error, no se llama al aviso.

El diálogo Material 3 es modal, no se cierra al hacer clic fuera ni con Escape, tiene icono informativo y un único botón `Entendido`. El texto implementado es:

> Su equipo no dispone de compatibilidad Vulkan utilizable. SuelosAR utilizará automáticamente un motor gráfico alternativo.
>
> Esto podría ocasionar un rendimiento menor o tiempos de carga más prolongados en los mapas.
>
> La aplicación seguirá funcionando normalmente

Al pulsar `Entendido`, guarda `windows_vulkan_fallback_notice_acknowledged = true` en SharedPreferences. La clave no contiene versión y se guarda en el perfil de usuario de Windows, fuera de la instalación y del inventario administrado. El diálogo se cierra solo si SharedPreferences confirma la escritura. Si devuelve `false` o lanza una excepción, se registra el fallo y el diálogo permanece disponible para reintentar; el estado no se marca como confirmado en memoria. Un cerrojo de proceso evita diálogos duplicados durante la sesión.

En Vulkan compatible no se consulta ni cambia la preferencia. En Android tampoco se consulta ni cambia. La persistencia durante reinicios quedó simulada en tests. La conservación por Setup/diferencial se apoya en que el archivo de SharedPreferences está bajo `%APPDATA%\com.example\suelosar`, no en el directorio de instalación; no se ejecutó una actualización durante esta tarea.

## Archivos del cambio

- `lib/gis/windows_vulkan_fallback_notice.dart` — servicio de presentación, modal y persistencia.
- `lib/gis/gis_map_screen.dart` — habilita el aviso solo para fallback Vulkan de Windows y lo invoca desde GIS listo.
- `test/gis/windows_vulkan_fallback_notice_test.dart` — elegibilidad, texto, confirmación, persistencia, reinicio, errores y duplicados.

No se modificaron `SettingsService`, Android, el actualizador diferencial, ZIP, HTTP, manifiestos, worker ni rollback. Se usa `shared_preferences` ya resuelto en el proyecto; no se agregó ni actualizó dependencia.

## Tests y validación

La batería GIS enfocada ejecutada durante esta tarea terminó con **77 pruebas aprobadas**, incluyendo los tests nuevos del aviso, selección de renderer, Android y regresiones GIS:

```text
flutter test --no-pub test/gis/windows_vulkan_fallback_notice_test.dart test/gis_renderer_selection_test.dart test/gis_render_performance_test.dart test/gis_repository_lifecycle_test.dart test/gis_render_metrics_test.dart test/multi_coverage_repository_test.dart test/offline_reference_map_layer_math_test.dart test/maplibre_reference_basemap_test.dart test/maplibre_polygon_style_test.dart test/maplibre_polygon_geometry_test.dart test/maplibre_feature_selection_test.dart test/maplibre_geographic_annotations_test.dart test/maplibre_measurement_data_test.dart test/province_boundary_visibility_test.dart test/province_overlay_stacking_test.dart test/cordoba_alpha_registration_test.dart
exit code: 0 — 77 pruebas aprobadas.
```

Log/metadatos: `D:\SuelosAR-HyperV-QA\Evidence\VulkanNotice-20261116-01\focused-gis-regression.log` y `focused-gis-regression.meta.txt`. Durante el test que simula un fallo de escritura, el logger informó que no está disponible el plugin de ruta en el test (`MissingPluginException`); es una limitación del test runner y no un fallo de la prueba. El logger de producción atrapa errores de logging y no interrumpe GIS.

La corrida focal final preservada del aviso y selector terminó con **13 pruebas aprobadas**:

```text
flutter test --no-pub test/gis/windows_vulkan_fallback_notice_test.dart test/gis_renderer_selection_test.dart
exit code: 0
```

Log: `D:\SuelosAR-HyperV-QA\Evidence\VulkanNotice-20261116-01\focused-tests.log`.

```text
flutter analyze --no-pub
exit code: 0 — No issues found.
```

Log/metadatos: `D:\SuelosAR-HyperV-QA\Evidence\VulkanNotice-20261116-01\flutter-analyze-final.log` y `flutter-analyze-final.meta.txt`. El primer análisis había señalado una importación innecesaria; se quitó y el análisis final pasó limpio.

```text
dart format --output=none --set-exit-if-changed <gis_map_screen.dart, windows_vulkan_fallback_notice.dart, windows_vulkan_fallback_notice_test.dart>
exit code: 0 — 0 archivos cambiados.

git diff --check
exit code: 0.
```

La prueba de persistencia usa la implementación real `SharedPreferencesWindowsVulkanFallbackNoticePreferences` y confirma la clave estable. Los tests de Android/Vulkan compatible verifican que no se lea ni escriba la preferencia. La falla de escritura simulada deja el diálogo abierto y la preferencia falsa. La prueba de reinicio limpia solo el cerrojo del proceso y lee la preferencia persistida.

## Build Windows y evidencia Hyper-V

Se compiló Windows Release en un snapshot aislado, sin instalar ni reemplazar la aplicación existente:

```text
flutter pub get --offline
exit code: 0 — versiones resueltas sin cambios.

flutter build windows --release --no-pub --dart-define=SUelosAR_MAPLIBRE_NATIVE=true --dart-define-from-file=C:\Users\jerem\suelosar\.vscode\supabase.env.json
exit code: 0 — 453.29 s; 2026-11-16 23:28:40Z–23:36:13Z.
```

Hubo dos intentos de build fallidos por enlaces de plugins copiados como directorios en el snapshot (`windows/.../.plugin_symlinks`, luego `linux/.../.plugin_symlinks`). Sus logs se conservaron. Se movieron esas copias generadas dentro de `snapshot-preserved-generated` para preservarlas, Flutter recreó los enlaces y el tercer intento terminó correctamente. La advertencia CMake deprecada de `maplibre_native` y `LNK4078` quedaron registradas; no impidieron la compilación.

El Release contiene 436 archivos, 809,093,190 bytes. El ejecutable es 1.8.2+27, no firmado, SHA-256 `f319b281bf3a6ff4212f4181766eaf55a47b88e0dabbf563ff3c99253090ccfd`. Se verificó la presencia de `maplibre_native_plugin.dll`, `maplibre-native-c.dll` y `flutter_windows.dll`. Los hashes están en `D:\SuelosAR-HyperV-QA\Evidence\VulkanNotice-20261116-01\release-artifact-hashes.csv`.

El Release se copió a:

`C:\Users\SuelosARQA\Desktop\SuelosAR-VulkanNotice-20261116\Release`

La transferencia de 436 archivos terminó con exit code 0 en 119.24 s. El hash SHA-256 del `suelosar.exe` del invitado coincide con el candidato (`f319b281…90ccfd`). También se dejaron `Abrir candidato SuelosAR.cmd` y `LEEME.txt` en la carpeta raíz de esa ubicación.

Antes de transferir, la clave estaba ausente del archivo de preferencias del usuario QA. La instalación previa sigue intacta: ejecutable instalado `131c10a5…d2d8fc4`; el candidato se ejecuta desde una carpeta separada. No se cambió ni se regeneró el manifiesto diferencial, no se ejecutó el instalador y no se lanzó SuelosAR.

### Resultado visual

La automatización gráfica de VMConnect sigue bloqueada por el nivel de integridad ya documentado. No abrí la VMConnect ni intenté eludir ese límite. Por ello **no se verificó visualmente** que aparezca el diálogo, que GIS quede visible detrás, ni que el aviso desaparezca tras aceptar y reiniciar.

La prueba manual quedó preparada en `C:\Users\SuelosARQA\Desktop\SuelosAR-VulkanNotice-20261116\LEEME.txt`: ejecutar el `.cmd`, abrir GIS, confirmar el aviso después de `gis-ready`, pulsar `Entendido`, cerrar y repetir para verificar que no vuelva. El log esperado es `%APPDATA%\com.example\suelosar\logs\gis.jsonl`; la clave persistida debe ser `true` en `%APPDATA%\com.example\suelosar\shared_preferences.json`. No se deben editar a mano las preferencias ni usar el actualizador para esta validación.

## Repositorio y límites

- Repositorio: `C:\Users\jerem\suelosar`, rama `main`, HEAD `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`.
- El directorio de trabajo solicitado por el contexto no tiene metadatos Git; se continuó en el repositorio `main` inspeccionado en la tarea previa. Se preservaron sus cambios concurrentes.
- Sin commits, push, tags, publicaciones ni cambios al actualizador.
- No se ejecutó la suite completa ni se probó en un Windows con hardware Vulkan real.
- El comportamiento de la aplicación queda implementado y automatizado; la aceptación visual real en Hyper-V queda pendiente de la sesión interactiva.

**`AVISO IMPLEMENTADO — VALIDACIÓN VISUAL HYPER-V PENDIENTE`**
