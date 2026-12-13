# Estado de publicación — actualizador diferencial de Windows (1.8.2+27)

**Resultado:** `NO LISTA PARA PUBLICAR`

La fuente compila para Windows MapLibre, los 551 tests de la suite terminan sin fallos, y se generaron y verificaron un Setup y un paquete diferencial nuevos. El Setup exacto se instaló en la VM de QA y sus 439 archivos coincidieron con el Release copiado. El candidato todavía no cumple aceptación integral: no se validó el recorrido HTTP/UI/UAC real ni el paquete diferencial exacto aplicado desde el baseline 1.8.1, no hubo prueba visual GIS/PDF ni persistencia de datos de usuario, y el instalador no está firmado.

## Repositorio y protección

- Repositorio canónico: `C:\Users\jerem\suelosar`.
- Rama `main`; HEAD `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`.
- El árbol ya estaba modificado y contenía numerosos archivos sin seguimiento de Córdoba, MapLibre, GIS, updater, informes y evidencias. Se conservaron. No se cambió de rama ni se hizo reset, clean, stash, commit, push, merge o publicación.
- Cambios de código/documentación de esta continuación: `pubspec.yaml` (1.8.2+27), `lib/services/windows_update_service_io.dart`, `test/services/windows_update_service_test.dart`, `test/services/windows_update_preview_controller_test.dart`, `test/widgets/windows_update_preview_test.dart`, `lib/gis/engine/maplibre_engine.dart`, `lib/gis/multi_coverage_repository.dart`, `lib/gis/offline_reference_map_layer.dart` y este informe. Los restantes cambios y untracked son preexistentes y no se descartaron.
- La API pública de `eljerexd/Web-SuelosAR` respondió `v1.8.0`, estable, publicada el 14/11/2026; no había conflicto público con `1.8.2+27` al consultar. No se publicó nada.
- No se leyó ni empaquetó configuración privada. El log de build registra `PRIVATE_CONFIG=not read or included`.

## Cambios y validación de código

- Se agregó una prueba que comprueba que un error excepcional al consultar metadatos diferenciales no impide ofrecer el Setup completo ya verificado.
- Se conservaron las pruebas de preview con su comportamiento de desarrollo condicionado a `SUelosAR_UPDATE_PREVIEW`; la build final no define esa bandera.
- Se añadieron getters de estado marcados para pruebas a `MapLibreEngine`, requeridos por las pruebas de integración existentes. Los otros dos cambios GIS son de estilo/analyzer.
- Las siete fallas de la ejecución previa de 541 aprobadas se explicaban por seis tests de preview ejecutados con modo de preview apagado y una comprobación estática del selector del helper. La suite final completa pasó sin fallos después de las correcciones; Home también pasó.
- `flutter test --no-pub --dart-define=SUelosAR_UPDATE_PREVIEW=true`: exit 0, **551 aprobados, 0 fallidos, 1 omitido**, 39,45 s; 15/11/2026 23:13:56–23:14:36 -03. El omitido es `test/services/windows_update_tls_live_test.dart`: está gated por `SUELOSAR_RUN_LIVE_TLS_TEST` y el test todavía apunta al release público obsoleto `v1.7.0`. No se trató como un test pasado.
- Pruebas enfocadas previas, sobre el mismo estado de fuente: grupo central del updater/manifiesto/servicio **75 aprobadas**; grupo UI/config **56 aprobadas**; preview widgets con modo habilitado **10 aprobadas**. Logs copiados a `BuildEvidence\ArtifactValidation` y logs originales preservados en sus carpetas previas.
- `flutter analyze --no-pub`: exit 0, `No issues found!`, 7,3 s.
- `dart format --set-exit-if-changed` sobre los siete Dart tocados: exit 0, 0 archivos modificados.
- `git diff --check`: exit 0.
- No hay una suite nativa C++ independiente identificada. El helper fue compilado con el Release; las ejecuciones reales previas de aplicación/rollback/recovery están en los informes anteriores y no prueban por sí mismas el paquete de esta build.

## Build y artefactos

Carpeta nueva de candidato:

`D:\SuelosAR-HyperV-QA\Candidates\1.8.2+27-final-source-20261115-2315`

Build de producción, exit 0 (60,5 s de Flutter; 23:14:50–23:15:51 -03):

```text
flutter build windows --release --no-pub --build-name=1.8.2 --build-number=27 --dart-define=SUelosAR_MAPLIBRE_NATIVE=true
```

Hubo un intento inicial con `--build-dir=build-windows-final-20261115-225433`, rechazado por Flutter con exit 64 porque esa opción no existe. El intento se conserva en el candidato anterior; la build final usó el directorio de salida estándar y terminó correctamente.

| Archivo | Bytes | SHA-256 |
|---|---:|---|
| `FullSetup\SuelosAR-Setup-1.8.2+27.exe` | 702.758.365 | `f25842241222b1510d9cf26f91a3881a7f3c46469901f8a425f096afec91025d` |
| `Differential\SuelosAR-Differential-1.8.2+27-win-x64-maplibre-native.zip` | 11.924.904 | `ca08a551d1b3f1f604f25cf95119d1cbba2d28228601c803894fe3db95c759b2` |
| `Differential\SuelosAR-Differential-Manifest-1.8.2+27-win-x64-maplibre-native.json` | 115.227 | `b6e57c402348b3ecf8c988b2796da580bbe9c22c8b9dff3d3836ced9d8ee8589` |
| `Release\suelosar.exe` | 957.440 | `93696e21e1bcd2d18367a4fb59270e396e3f97a0a900a5a8cf108126a8af28aa` |
| `Release\suelosar_update_helper.exe` | 221.184 | `03ec0bf6ca60f3557b3da65672194598b9dc966d9c6ac314fd373d7dbdcd2e11` |

Los sidecars SHA-256 del Setup, ZIP y manifiesto coinciden. La verificación de ZIP encontró 16/16 entradas declaradas, cero extras/duplicadas, tamaños y SHA-256 coincidentes; 26.228.713 bytes descomprimidos. El manifiesto declara baseline `1.8.1+26`, MapLibre nativo, 5 archivos agregados, 11 modificados, 0 eliminados y 421 sin cambios. El ZIP equivale al 1,697 % del Setup por tamaño de archivo. **Esto no mide bytes transferidos por HTTP.**

El Setup se compiló con Inno Setup 7.1.0, exit 0 (65,453 s). Authenticode indica `NotSigned`; SHA-256 sirve para comprobar integridad del archivo, no identidad/firma del publicador. No se realizó publicación.

## Prueba del Setup exacto en Hyper-V

- VM existente `SuelosAR-Windows-QA`, Generation 2. NIC mantuvo `Disconnected`; host Windows no recibió instalación.
- Antes de instalar se creó checkpoint `SuelosAR-Windows-QA-PreFinalSetup-1.8.2+27-20261116` (ID `fee43702-76ff-41a3-9372-0ed76205d59f`).
- PowerShell Direct transfirió el Setup en 65,15 s. SHA-256 huésped `f2584224…91025d`, coincidente.
- Comando dentro del huésped: Setup `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /LOG=...`; exit 0, 61,55 s. Versión instalada `1.8.2+27`; los 439 archivos instalados coincidieron en longitud y SHA-256 con `Release-inventory.json`.
- La VM ya contenía otro candidato no publicado con el mismo `1.8.2+27`. Al reemplazar esos archivos por otra compilación con el mismo número, el manifiesto anterior mantuvo sus metadatos y mostró 11 diferencias de hash. Esto es consecuencia de probar dos contenidos distintos bajo una misma versión/build; esos dos binarios no deben distribuirse como la misma release. El intento quedó registrado, no se declaró válido.
- Se preservó el estado posterior a esa instalación en checkpoint `SuelosAR-Windows-QA-PostFinalSetupCandidateTest-20261116` (ID `b217dd06-8a56-4b3b-8f84-3a7230cf4daa`) y se restauró el checkpoint inmediatamente anterior. Estado final consultado: Windows ejecutándose, app cerrada, 1.8.2+27, manifiesto conocido con 432 archivos administrados, 0 ausentes y 0 hashes distintos, 0 temporales `suelosar-update-*`, 0 tareas de actualización activas, NIC desconectada, C: con 65,73 GB libres. Checkpoints anteriores y los dos nuevos permanecen.
- Se inició `suelosar.exe` una vez desde PowerShell Direct y se esperaron 18 s; el script de consulta terminó exit 1 por un error de sintaxis al comprobar el PID (`Get-Process ... -eq $null`). El proceso de prueba se detuvo; una lectura corregida confirmó que el manifiesto aún tenía 11 hashes distintos. No se volvió a lanzar la app. El intento no valida la regeneración del manifiesto. La evidencia está en `hyperv-startup-manifest-check-attempt.txt`.

Evidencia de build, inventario, instalación y estado final: `BuildEvidence\ArtifactValidation`. Evidencia previa de worker, rollback y recuperación: carpetas de candidatos referenciadas por `WINDOWS_DIFFERENTIAL_UPDATER_FINAL_QA_20261115_ES.md` y los informes Hyper-V anteriores.

## Criterios que siguen bloqueando la publicación

1. **Flujo HTTP y bytes reales:** no se descargó el manifiesto ni el ZIP desde un servidor en una prueba de red, no se contrastaron bytes enviados/recibidos, y no se ejecutaron timeout, pérdida de red, cancelación, retry ni checksum incorrecto por esa ruta. La VM mantuvo su NIC desconectada. La comparación ZIP/Setup es solo tamaño en disco.
2. **Endpoint de staging:** el servicio exige HTTPS y valida metadatos/URLs de GitHub del repositorio oficial. No hay un endpoint de staging local aislado que reproduzca el protocolo sin relajar la política de producción.
3. **UI y UAC:** no se recorrió el popup normal hasta descarga, elevación, helper, reinicio ni cancelación de UAC. Setup silencioso por PowerShell Direct no acredita UAC ni el flujo de usuario.
4. **Aplicación diferencial exacta:** el paquete final nuevo fue validado en disco pero no aplicado desde el manifiesto baseline real 1.8.1+26 en la VM. Los tests previos del helper/rollback/recovery corresponden a candidatos anteriores y no sustituyen esta validación del conjunto exacto.
5. **Datos de usuario:** no se sembraron ajustes, favoritos ni archivos identificables, ni se verificó su supervivencia al delta, Setup y rollback.
6. **GIS/PDF visual:** no hay capturas reales ni comprobación visual del renderer MapLibre, Buenos Aires/Santa Fe/Córdoba, etiquetas, catálogo o PDFs. No se usó VMConnect/automatización visual.
7. **Integridad de ZIP:** la prueba de artefacto verifica nombres, cantidades, tamaños y hashes; queda una limitación de endurecimiento: la librería de ZIP puede decodificar ciertos metadatos/contenidos (incluidos enlaces simbólicos) antes de que el stager aplique sus rechazos y límites de inventario. Hace falta un preflight de tamaños/rutas seguro antes de descomprimir para considerar cubiertos los ZIP maliciosos.
8. **Firma:** el Setup final carece de Authenticode. No se deshabilitó SmartScreen, Smart App Control, Defender ni UAC.

## Estado final

- Rama `main`; HEAD sin cambios; working tree sigue dirty con modificaciones y archivos sin seguimiento anteriores más los cambios detallados arriba y este informe. No hubo operaciones de Git que alteren historia.
- Versión candidata: `1.8.2+27`, renderer `maplibre-native`.
- Setup y diferencial están en la carpeta de candidato indicada, con sidecars e inventario. Son artefactos de QA/revisión, no autorizados para publicación.
- VM: `SuelosAR-Windows-QA` en ejecución, estado conocido restaurado, aplicación cerrada, instalación/manifiesto previos coherentes, red desconectada, no se eliminaron checkpoints.

## Evidencia reproducible

- Suite completa: `BuildEvidence\ArtifactValidation\full-flutter-suite.log` y `full-flutter-suite-metadata.txt`.
- Analyzer: `BuildEvidence\ArtifactValidation\flutter-analyze-final.log`.
- Formato y diff check: `BuildEvidence\ArtifactValidation\dart-format-check.log`, `git-diff-check.log`.
- Hashes, inventario, validación ZIP, Setup en Hyper-V y estado restaurado: `BuildEvidence\ArtifactValidation\`.
- Logs de compilación del Release, builder diferencial e Inno Setup: `BuildEvidence\flutter-build-windows.log`, `differential-package.log`, `full-setup.log`.

## Siguiente validación necesaria

Usar una instalación 1.8.1+26 desde el checkpoint verificado y el entorno de staging HTTPS configurado explícitamente para pruebas, ejecutar desde la UI normal el paquete exacto de esta carpeta, contrastar contadores HTTP cliente/servidor, UAC, rollback y persistencia, y validar GIS/PDF mediante una sesión visual autorizada. Antes de publicar, resolver la validación previa contra ZIP maliciosos y obtener la firma Authenticode del proceso legítimo de release. No subir estos assets hasta cerrar esos puntos.

`NO LISTA PARA PUBLICAR`


