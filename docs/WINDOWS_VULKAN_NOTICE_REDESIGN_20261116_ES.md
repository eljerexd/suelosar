# Rediseño del aviso de compatibilidad gráfica

**Fecha:** 16/11/2026
**Estado:** rediseño implementado y validado en pruebas; validación visual en la aplicación Windows pendiente.

## Cambios

Se compactó el diálogo Material 3 del aviso Vulkan: panel limitado a 560 px, esquinas de 22 px, superficie cálida, sombra discreta y contenido alineado a la izquierda. El encabezado combina icono verde suave, título y línea secundaria. El cuerpo usa el texto solicitado y un contenedor informativo; queda un solo botón verde `Entendido`, con foco inicial.

En 1440×900 el panel queda dentro del límite de ancho y debajo de 400 px de alto. En una ventana de 360×640 el contenido se ajusta sin overflow.

El cambio se limita a la presentación del diálogo en `lib/gis/windows_vulkan_fallback_notice.dart` y a sus pruebas en `test/gis/windows_vulkan_fallback_notice_test.dart`. No se cambió el selector del renderer, la detección Vulkan, cuándo aparece el aviso, el alcance Windows, la clave de SharedPreferences ni la lógica de confirmación. Los textos son:

> Tu equipo no pudo inicializar Vulkan. Para que puedas seguir utilizando SuelosAR, cambiamos automáticamente al motor gráfico alternativo.

> Los mapas podrían tardar más en cargar o tener menor fluidez.

## Validación automatizada

| Comando | Código | Resultado |
|---|---:|---|
| `flutter test --no-pub test/gis/windows_vulkan_fallback_notice_test.dart test/gis_renderer_selection_test.dart` | 0 | 15 pruebas aprobadas: elegibilidad Windows/Android, condición Vulkan, persistencia, confirmación, duplicados, ancho, adaptación estrecha y selección del renderer. |
| `dart format --output=none --set-exit-if-changed lib/gis/windows_vulkan_fallback_notice.dart test/gis/windows_vulkan_fallback_notice_test.dart` | 0 | 0 archivos cambiados. |
| `flutter analyze --no-pub lib/gis/windows_vulkan_fallback_notice.dart test/gis/windows_vulkan_fallback_notice_test.dart test/gis_renderer_selection_test.dart` | 0 | Sin problemas. |
| `git diff --check` | 0 | Sin errores de whitespace. |

La prueba de ventana de escritorio mide la tarjeta `Material` del diálogo, no el `Dialog` exterior que ocupa el viewport completo. La tarjeta medida respeta el máximo de 560 px.

## Candidato Windows aislado

Para mantener la instalación y artefactos anteriores, se reutilizó el snapshot de build `D:\SuelosAR-HyperV-QA\Candidates\VulkanNotice-20261116\source`. Los archivos de origen que determinan la selección del renderer, el aviso, el tema y las dependencias se compararon con el repositorio; únicamente el archivo de presentación del aviso difería antes de copiar el cambio. El ejecutable previo se preservó en `snapshot-preserved\Release-before-dialog-design` (436 archivos; 809,093,190 bytes).

Build:

```text
flutter build windows --release --no-pub --dart-define=SUelosAR_MAPLIBRE_NATIVE=true --dart-define-from-file=C:\Users\jerem\suelosar\.vscode\supabase.env.json
exit code: 0; 76.65 s
```

- Versión del ejecutable: `1.8.2+27`.
- SHA-256 del `suelosar.exe`: `253D257D99D81AC7DEA3846E9560BD23468D6B1931A8B5A708566F60A6692D8E`.
- Release: 436 archivos; 809,093,330 bytes.
- El SHA-256 del ejecutable en la VM coincide con el local.
- Candidato copiado a `C:\Users\SuelosARQA\Desktop\SuelosAR-VulkanNotice-Design-20261116\Release`.
- No se ejecutó el instalador ni se reemplazó la aplicación instalada. El ejecutable instalado conserva SHA-256 `131C10A5FEE6D822C14F3359D019263FA3CD02048EFDDA2DF501B9B25D2D8FC4`.
- El candidato todavía no se lanzó. Para preparar la vista solicitada, la preferencia QA se cambió temporalmente de `true` a `false`, modificando únicamente el valor de `flutter.windows_vulkan_fallback_notice_acknowledged` en el JSON. Se comprobó que el resto del archivo quedó byte por byte igual al normalizar ese valor. El respaldo íntegro está en `C:\Users\SuelosARQA\Desktop\SuelosAR-VulkanNotice-Design-20261116\StateBackup\shared_preferences.before-dialog-preview.json` (SHA-256 `1D1860D3E97CC51213DD835C42F6955C7A526A7D2E0F091B2B7AADB8D1F5D408`). Al pulsar `Entendido`, la app volverá a guardar `true`.
- El primer intento de preparar esa preferencia usó `-AsHashtable`, opción que el PowerShell de la VM no soporta. Se detectó antes de abrir SuelosAR, se restauró el JSON exacto desde el respaldo y se verificó su SHA-256. El segundo intento cambió solo el booleano objetivo mediante reemplazo puntual y validó que el JSON siga siendo válido.

## Captura y límite de validación visual

No hay una captura válida de la aplicación Windows. Se probó generar un golden del widget: la imagen resultante usó la fuente sustitutiva Ahem de Flutter Test (letras como bloques), por lo que se conservó solo como evidencia de intento, no como representación del diseño. Una segunda captura intentando cargar Segoe UI quedó sin terminar; se detuvo y su código fue 1. Evidencia de estos intentos: `D:\SuelosAR-HyperV-QA\Evidence\VulkanNoticeDesign-20261116\`.

La instalación existente se mantuvo intacta. La preferencia de aviso se preparó temporalmente en `false` con respaldo para que la próxima apertura del candidato pueda mostrarlo. La interfaz gráfica de Hyper-V no se automatizó, y por ello no se verificaron en pantalla el aspecto final, el clic, el foco ni la persistencia tras reiniciar el candidato. Las pruebas widget cubren el clic y la preferencia persistente; la comprobación visual real sigue pendiente. El candidato aislado queda disponible para esa revisión sin instalarlo.

## Estado del repositorio

- Repositorio utilizado: `C:\Users\jerem\suelosar`.
- Rama: `main`; HEAD: `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`.
- El repositorio ya tenía otros cambios modificados y sin seguimiento; se preservaron. No se cambió `lib/gis/gis_map_screen.dart` durante este rediseño.
- No se modificaron el renderer, MapLibre, FlutterMap, Android, updater, preferencias existentes ni dependencias. No hubo commits, push o publicación.

**Resultado:** rediseño y validación automatizada aprobados; aceptación visual real todavía pendiente.
