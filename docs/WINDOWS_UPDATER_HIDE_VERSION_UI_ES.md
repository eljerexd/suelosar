# Ocultar versiones y builds en la interfaz del actualizador

**Fecha:** 17 de noviembre de 2026
**Resultado:** cambios de UI implementados y validados por pruebas; captura visual de Hyper-V no obtenida.

## Cambios

La interfaz ahora muestra estados genéricos sin identificadores de versión/build:

- El diálogo usa `Nueva actualización disponible`.
- El popup mantiene `Descarga completada`, elimina la fila de versión y muestra `El paquete de actualización se descargó y verificó.`.
- Se conserva `Actualizar y reiniciar`.
- La versión instalada, la versión remota, las notas de release y los mensajes dinámicos de error no se muestran con números: la capa de texto del UI elimina SemVer/build antes de renderizarlos.
- También se sanitizan los mensajes de inicio de actualización. El diálogo de éxito conserva su flujo, sin mostrar la versión recibida.

La comparación SemVer/build, manifiestos, selección del paquete, HTTP, SHA-256, extracción ZIP, helper, UAC, journal, rollback y recuperación no se modificaron. Los valores de versión permanecen en estado/API internos. Las propiedades `installedVersion` y `downloadVersion` siguen disponibles para la lógica y no producen una fila visible.

## Archivos de la UI y pruebas

Archivos Dart relacionados con este cambio:

- `lib/widgets/windows_update_ui_text.dart` (nuevo sanitizador).
- `lib/widgets/windows_update_availability_dialog.dart`.
- `lib/widgets/windows_update_status_indicator.dart`.
- `lib/widgets/windows_update_status_popover.dart`.
- `lib/widgets/windows_update_success_dialog.dart`.
- `lib/main.dart` y `lib/screens/home_screen.dart` (mensajes de inicio en la UI).
- `test/windows_update_status_indicator_test.dart`.
- `test/widgets/windows_update_preview_test.dart`.
- `test/widgets/windows_update_success_dialog_test.dart`.
- `test/widgets/windows_update_install_popup_test.dart`.
- `test/widgets/windows_update_ui_text_test.dart` (nuevo).

Los tests cubren identificadores `1.8.2+27`, `1.8.3`, SemVer/build, notas de release y mensajes de error, textos genéricos, el popup completado, la ausencia de filas de versión y la continuidad de las acciones del diálogo.

## Validación y artefactos

Evidencias bajo `D:\SuelosAR-HyperV-QA\UpdaterUiNoVersionValidation-20261117`:

| Comando | Resultado |
|---|---|
| `flutter test --no-pub --dart-define=SUelosAR_UPDATE_PREVIEW=true test/windows_update_status_indicator_test.dart test/widgets/windows_update_preview_test.dart test/widgets/windows_update_success_dialog_test.dart test/widgets/windows_update_install_popup_test.dart test/widgets/windows_update_ui_text_test.dart` | Primer intento: exit 1, 32 pasaron y 2 fallaron porque el finder encontró el mismo texto en indicador y diálogo. Segundo intento: exit 1, 32 pasaron y 2 fallaron por un finder demasiado restrictivo y la misma ambigüedad restante. Tercer intento, con finder acotado correctamente: exit 0, 34/34 pasaron. Logs de los tres intentos preservados. |
| `flutter test --no-pub --dart-define=SUelosAR_UPDATE_PREVIEW=true test/windows_update_status_indicator_test.dart test/widgets/windows_update_ui_text_test.dart` | Exit 0; 17/17 pasaron, incluidos mensajes de inicio. |
| `flutter test --no-pub test/services/windows_update_service_test.dart test/services/windows_differential_update_test.dart test/services/windows_installation_manifest_test.dart test/services/windows_differential_zip_preflight_test.dart test/services/windows_update_staging_configuration_test.dart` | Exit 0; 87/87 pasaron. Comparación, selección, manifiestos y ZIP siguen cubiertos. |
| `flutter analyze` | Exit 0; “No issues found”, 123,5 s. |
| `dart analyze` sobre los 12 Dart de UI/tests modificados | Exit 0; sin problemas. |
| `dart format --output=none --set-exit-if-changed` sobre los mismos 12 archivos | Exit 0; 0 archivos requirieron formato. |
| `git diff --check` | Exit 0. |

No se repitió la suite completa. Logs, comandos y resultados están en la carpeta de evidencia indicada; los dos intentos fallidos no fueron eliminados ni reemplazados.

Comandos finales focalizados (ambos exit 0):

```text
dart analyze lib/main.dart lib/screens/home_screen.dart lib/widgets/windows_update_availability_dialog.dart lib/widgets/windows_update_status_indicator.dart lib/widgets/windows_update_status_popover.dart lib/widgets/windows_update_success_dialog.dart lib/widgets/windows_update_ui_text.dart test/windows_update_status_indicator_test.dart test/widgets/windows_update_preview_test.dart test/widgets/windows_update_success_dialog_test.dart test/widgets/windows_update_install_popup_test.dart test/widgets/windows_update_ui_text_test.dart

dart format --output=none --set-exit-if-changed lib/main.dart lib/screens/home_screen.dart lib/widgets/windows_update_availability_dialog.dart lib/widgets/windows_update_status_indicator.dart lib/widgets/windows_update_status_popover.dart lib/widgets/windows_update_success_dialog.dart lib/widgets/windows_update_ui_text.dart test/windows_update_status_indicator_test.dart test/widgets/windows_update_preview_test.dart test/widgets/windows_update_success_dialog_test.dart test/widgets/windows_update_install_popup_test.dart test/widgets/windows_update_ui_text_test.dart

git diff --check
```

Se generó una preview Release aislada del diálogo con los widgets actuales copiados 4/4 y datos ficticios `1.8.2+27`; no incluye cliente de red ni worker y no es un Setup ni una build completa de SuelosAR. Comando `flutter build windows --release --no-pub`: exit 0. EXE SHA-256 `D73802FBC09B23910A5CE11E89B8D3EEB2D901304F07259CACD4C0BFB8635B8E`; ZIP QA SHA-256 `4ABDE393F07816C0CDA3598E85B179ABF7B4E78E0405DC6BA6AC308F2790121B` (11.615.395 bytes). Se transfirió al directorio separado `PreviewBuildRelease` de la VM y se verificaron hashes.

La captura prevista era `C:\Users\Public\Documents\SuelosAR-Updater-UI-QA-20261117\update-availability-dialog.png`. La tarea interactiva quedó en `Running`, abrió dos procesos de preview y no produjo PNG, marcador de éxito ni marcador de error. La captura falló; no se presenta una imagen inexistente como validación visual. Se detuvieron únicamente esos dos procesos de la preview y se quitó su tarea temporal. No se ejecutó SuelosAR instalado, no se pulsó Actualizar, no se ejecutó worker y no se instaló Setup.

Identidad de preview y logs: `preview-build-release-identity.txt`, `preview-vm-release-capture-run.txt`, `preview-release-vm-transfer-result.txt`. Los intentos Debug y Release y sus logs permanecen en la misma carpeta.

## Estado del repositorio

Repositorio inspeccionado: `C:\Users\jerem\suelosar`, rama `main`, HEAD `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`. El árbol tenía cambios previos en GIS/MapLibre, updater diferencial, Córdoba, pruebas y documentos; se preservaron. No hubo cambios de rama, commit, push, publicación, reset ni clean. No se modificaron servicios de actualización, archivos nativos del worker, el Setup ni el paquete diferencial ni dependencias.

La validación de los textos y los tests pasó. **La apariencia final en Hyper-V queda pendiente de una captura real**; la preview transferida está en carpeta separada y no fue instalada sobre SuelosAR.
