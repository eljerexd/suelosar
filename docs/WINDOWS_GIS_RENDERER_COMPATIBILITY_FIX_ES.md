# Corrección de compatibilidad del renderer GIS en Windows

**Fecha:** 16/11/2026
**Versión candidata:** 1.8.2+27
**Estado:** `CORRECCIÓN IMPLEMENTADA — QA PENDIENTE`

## Causa confirmada

La traza preservada de la instalación 1.8.2+27 falla en `DesktopPlugin.vulkanContext` con `Bad state: vkCreateInstance failed.` antes de que MapLibre Native llegue a su fallback interno de textura CPU. La VM tiene el loader Vulkan, pero no un ICD/dispositivo Vulkan utilizable. Cambiar solo la textura de GPU a CPU no resuelve ese fallo.

La evidencia previa está en `docs/WINDOWS_GIS_MAPLIBRE_RUNTIME_ERROR_ES.md`, `docs/WINDOWS_GIS_MAPLIBRE_HYPERV_DIAGNOSIS_ES.md` y `D:\SuelosAR-HyperV-QA\Evidence\RuntimeGISLogs-20261116-01\run-20261116-215717Z`. En esta tarea no se volvió a abrir GIS antes de instalar el candidato.

## Solución implementada

- Se agregó `GisRendererSelector`, que en Windows invoca la misma comprobación `DesktopPlugin.vulkanContext()` que usa `maplibre_native 0.4.0-pre.1`. Si el contexto se crea, conserva MapLibre; si lanza una excepción, elige `FlutterMapEngine` antes de montar MapLibre.
- Android no ejecuta la comprobación de Vulkan y conserva la selección MapLibre existente.
- Si MapLibre falla después de seleccionarse, la pantalla encadena `FlutterError.onError`, registra el error y cambia al motor FlutterMap. El error continúa hacia el handler anterior; no se silencia.
- El motor FlutterMap ya presente reutiliza la lectura PMTiles, la carga/cache de teselas, polígonos, selección/hit-testing, mapas de referencia offline, límites, etiquetas, localidades y demás capas construidas por `GisMapScreen`. No se introdujo otro renderer ni recursos online.
- Se agregaron fases visibles de inicio, cambio de renderer, carga offline, listo y error con botón de reintento. Los fallos conocidos de repositorio/tesela dejan de mostrarse como carga indefinida.
- Se agregó diagnóstico JSONL con versión/build, plataforma, renderer, etapa, rutas/coberturas y error; los valores se filtran para redactar patrones de credenciales. Ruta esperada para el ejecutable instalado: `%APPDATA%\com.example\suelosar\logs\gis.jsonl` (derivada de `path_provider_windows 2.3.0` y los metadatos del ejecutable).

La dependencia `maplibre_native 0.4.0-pre.1` ahora está declarada directamente porque el selector importa su comprobación de escritorio. La versión resuelta no cambió. No se cambió el actualizador diferencial, el worker, el journal, el rollback, los manifiestos remotos, la concurrencia PMTiles ni los artefactos Android.

## Archivos del código de esta corrección

- `lib/gis/engine/gis_renderer_selection.dart` — selección y comprobación Vulkan.
- `lib/gis/gis_runtime_diagnostics.dart` — logging local redactado.
- `lib/gis/gis_map_screen.dart` — estados de inicio, fallback y error; reintento y conservación de cámara.
- `test/gis_renderer_selection_test.dart` — prueba de selección por plataforma y error Vulkan.
- `pubspec.yaml` y `pubspec.lock` — declaración directa de la versión ya resuelta de `maplibre_native`.

El repositorio ya tenía otros cambios del proyecto en curso. Se preservaron; no se hizo commit, push, reset, limpieza ni cambio de rama. La versión 1.8.2+27 y la dependencia directa preexistían parcialmente en los diffs del usuario; esta tarea solo añadió `maplibre_native` como dependencia directa y su clasificación correspondiente en el lockfile.

## Validación automatizada

| Comando | Resultado |
|---|---|
| `flutter pub get --offline` en el snapshot aislado de compilación | Exit 0; sin actualización de versiones resueltas. |
| `flutter test --no-pub test/gis_renderer_selection_test.dart test/gis_render_performance_test.dart test/gis_repository_lifecycle_test.dart test/gis_render_metrics_test.dart test/multi_coverage_repository_test.dart test/offline_reference_map_layer_math_test.dart test/maplibre_reference_basemap_test.dart test/maplibre_polygon_style_test.dart test/maplibre_polygon_geometry_test.dart test/maplibre_feature_selection_test.dart test/maplibre_geographic_annotations_test.dart test/maplibre_measurement_data_test.dart test/province_boundary_visibility_test.dart test/province_overlay_stacking_test.dart test/cordoba_alpha_registration_test.dart` | Exit 0; **68 pruebas pasaron**. Log: `D:\SuelosAR-HyperV-QA\Evidence\GISRendererFix-20261116-02\focused-gis-tests.log`. |
| `flutter analyze --no-pub lib/gis/gis_map_screen.dart lib/gis/engine/gis_renderer_selection.dart lib/gis/gis_runtime_diagnostics.dart test/gis_renderer_selection_test.dart` | Exit 0; sin problemas. Log: `D:\SuelosAR-HyperV-QA\Evidence\GISRendererFix-20261116-02\focused-analysis.log`. |
| `dart format --output=none --set-exit-if-changed` sobre los cuatro archivos Dart de esta tarea | Exit 0; no había formato pendiente. |
| `git diff --check` | Exit 0; sin errores de espacios/diff. |

La primera ejecución aislada del test de selector tuvo un error de import por el nombre del paquete (`suelos_ar`); se corrigió a `suelosar` y la prueba quedó incluida en la ejecución final de 68 pruebas. No se ejecutó la suite Flutter completa. La batería enfocada incluye un test de rendimiento sintético existente, pero no se realizó un benchmark de usuario ni se infirió costo GPU.

## Build candidato

La build se realizó desde el snapshot `D:\SuelosAR-HyperV-QA\Candidates\GISRendererFix-20261116\source`, para no sobrescribir salidas previas. El manifiesto de fuentes tiene SHA-256 `558657d77955f25ce8dae265dc170b0bb3971c17cfbf7df66f9adb40008ba927`.

```text
flutter build windows --release --no-pub --dart-define=SUelosAR_MAPLIBRE_NATIVE=true --dart-define-from-file=C:\Users\jerem\suelosar\.vscode\supabase.env.json
Exit code: 0; 107.85 s; 2026-11-16 22:51:17Z–22:53:05Z.
```

El archivo de configuración se usó por ruta para reproducir la configuración existente; no se leyó ni se incluyó en el paquete. El Setup nuevo se generó en una carpeta única, sin reemplazar otros candidatos:

```text
powershell -NoProfile -File tool/build_windows_installer.ps1 -IsccPath "C:\Program Files\Inno Setup 7\ISCC.exe" -OutputDir <directorio único del candidato> -BuildDir build\windows\x64\runner\Release
Exit code: 0; 117.23 s; 2026-11-16 22:55:44Z–22:57:41Z.
```

| Artefacto | Identidad |
|---|---|
| `suelosar.exe` | 1.8.2+27; SHA-256 `131c10a5fee6d822c14f3359d019263fa3cd02048efdda2df501b9b25d2d8fc4`. |
| `maplibre_native_plugin.dll` | SHA-256 `503bb74fc93ee9fad90caddeb51413306046954f881c6903dacf430e61c93fae`. |
| `maplibre-native-c.dll` | SHA-256 `e94ab39919489692b1e17c5616a0034a7000264e2df85b6b0d62208fa1797373`. |
| `flutter_windows.dll` | SHA-256 `58aacd64492877c08a4b9566d2d9bd53cd475d31eb8d42b34f2a035e64a326e2`. |
| `SuelosAR-Setup-1.8.2+27.exe` | 701,197,028 bytes; SHA-256 `f2982d4299dcbe21dfca3c0f0b186e5eda3e6c517bb37ed0605be5ca9e59ab42`; sin firma Authenticode. |

La última release estable consultada por API era 1.8.0; 1.8.2+27 no se publicó. Este Setup es un candidato de QA y no se subió a GitHub.

## Resultado de instalación Hyper-V

Se usó la VM existente `SuelosAR-Windows-QA`, sin restaurar ni eliminar checkpoints. Antes de instalar se creó y verificó `SuelosAR-Windows-QA-PreGISRendererFixInstall-20261116` (ID `ee9ff172-c83f-47c2-bd6d-b2accf2576a7`). Se conservó también el checkpoint anterior `SuelosAR-Windows-QA-PreGIS-Diagnostic-20261116` (ID `ebe9dc4e-8c4a-4e72-92b1-282861059844`).

El Setup se transfirió con `Copy-Item -ToSession`: SHA-256 del archivo en anfitrión e invitado coincidió (`f2982d42…ab42`). Instalación silenciosa dentro de la VM:

```text
Start-Process -FilePath <Setup transferido> -ArgumentList /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /LOG=<setup-install.log> -Wait -PassThru
Exit code: 0; 96.04 s; 2026-11-16 23:01:46Z–23:03:22Z.
```

El instalador registra `Installation process succeeded`. El ejecutable instalado es 1.8.2+27 y su SHA-256 coincide exactamente con el candidato (`131c10a5…d2d8fc4`). El proceso no quedó activo. Evidencia: `D:\SuelosAR-HyperV-QA\Evidence\GISRendererFix-20261116-02\setup-install.log` y `guest-install-result.json`.

Después de instalar se volvieron a calcular los hashes completos de los tres PMTiles en la VM. Coinciden con el inventario previamente validado:

| Cobertura | Bytes | SHA-256 |
|---|---:|---|
| Buenos Aires | 171,770,615 | `06f4bc06806b99b16665abe2370611bd0e6eb33faad229ebe9f90c8ab90a7fbf` |
| Santa Fe | 65,985,455 | `096a35aa2921ec2ca8fed5e59c6af6b42f3171df73f8aa6777cbfba2f221d95d` |
| Córdoba | 77,400,595 | `c819fe856b84326be7d6df76cb64a10ab6c6dc62e0a9c4b3808c98540f1d1c08` |

### Limitación del manifiesto local

El manifiesto de instalación existente en `%LOCALAPPDATA%\SuelosAR\Manifests\installation-manifest.json` continúa indicando 1.8.2+27, pero contiene el SHA previo del ejecutable (`958e9608…f8f861`) y del plugin MapLibre (`980445ef…214e8`). La razón es que esta build de QA conserva la misma versión/build que la instalación anterior y `ensureTransitionBaseline()` considera vigente un manifiesto con versión/build iguales. No modifiqué ni regeneré el manifiesto para no reabrir el estado del actualizador diferencial, cuyo journal aprobado se debe preservar. **No ejecutar una prueba diferencial desde esta VM hasta corregir/renovar ese manifiesto de forma controlada.** Esto no impide la comprobación manual de GIS, pero sí limita el estado de updater de esta VM.

## QA visual pendiente

No se abrió GIS después de instalar el candidato. Por lo tanto no se afirma todavía que el fallback haya aparecido en runtime, que se haya visto el mapa, ni que exista paridad visual o funcional en Buenos Aires, Santa Fe y Córdoba. Tampoco hay captura visual del candidato.

La automatización gráfica de VMConnect quedó bloqueada previamente por diferencia de nivel de integridad. No se intentó elevarla ni sortearla. Para la verificación interactiva quedaron estos archivos en la VM:

`C:\Users\SuelosARQA\Desktop\SuelosAR-GIS-RendererFix-20261116\`

- `Abrir SuelosAR para validar GIS.cmd`
- `LEEME-validacion-GIS.txt`
- `setup-install.log`
- `SuelosAR-Setup-1.8.2+27.exe`

El instructivo pide abrir GIS una vez, esperar mapa, probar zoom/desplazamiento, búsqueda de Tandil, Rafaela y Córdoba capital, polígonos, selección, localidades y capas disponibles; luego comprobar `%APPDATA%\com.example\suelosar\logs\gis.jsonl`. Para validar el fallback, ese log debe indicar renderer `flutter-map`, una etapa de fallback y finalmente `gis-ready` con polígonos visibles. La siguiente evidencia necesaria es una captura de pantalla de GIS funcionando y el log generado por esa sesión.

## Límites y conclusión

- Los tests confirman decisiones de renderer, el fallo Vulkan simulado, Android sin probe y las regresiones de GIS cubiertas por la batería enfocada.
- La build Windows y la instalación del candidato en Hyper-V terminaron correctamente; los tres PMTiles mantienen sus hashes.
- El uso de MapLibre en una máquina Windows con Vulkan funcional queda cubierto por la selección simulada, no por una prueba en hardware Vulkan real.
- La carga y paridad visual real en Hyper-V siguen pendientes; las capas, selección y recuperación de etiquetas no se certifican visualmente hasta completar el paso manual.
- El actualizador diferencial y sus artefactos no se cambiaron ni se probaron en esta tarea.
- No se modificó el repositorio independiente `C:\Users\jerem\.codex\worktrees\5f76\suelosar`; el código validado es el de `C:\Users\jerem\suelosar`, rama `main`, HEAD `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`.

**`CORRECCIÓN IMPLEMENTADA — QA PENDIENTE`**
