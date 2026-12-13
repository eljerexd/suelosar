# SuelosAR 1.8.1 — Preparación final de release (QA 2026-11-16)

## Veredicto

**NO LISTA PARA PUBLICAR 1.8.1**

Se generó y probó un candidato reproducible 1.8.1+26, y la migración del instalador 1.8.0 a ese candidato funcionó en la VM QA. No queda demostrado el flujo diferencial completo desde la interfaz normal ni la carga visual del GIS en Windows. Publicarlo ahora como release validada excedería la evidencia.

## Alcance y preservación

- Repositorio canónico: `C:\Users\jerem\suelosar`
- Rama y HEAD: `main`, `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`.
- El árbol ya tenía numerosos cambios y archivos sin seguimiento antes de esta tarea. Se conservaron; no se hizo checkout, reset, clean, commit, push, tag ni publicación.
- El único archivo nuevo en el repositorio canónico por esta tarea es este informe.
- El código y los artefactos de candidato, sus logs y evidencia de VM están fuera del repositorio, bajo `D:\SuelosAR-HyperV-QA\Candidates\1.8.1-Final-Release-20261116-01` y `D:\SuelosAR-HyperV-QA\Evidence\1.8.1-Final-Release-20261116-01`.
- No se modificó el repositorio de distribución `eljerexd/Web-SuelosAR`, ni se publicó o subió ningún archivo.
- `git diff --check` del repositorio canónico: código 0. El status previo existente continúa intacto.

## Identidad del candidato

- Versión: `1.8.1+26`; renderer configurado: `maplibre-native`.
- Snapshot aislado de BuildSource: 1.558 archivos; SHA-256 del manifiesto de snapshot `E056CA1DB215D93FCA4179A529B1AC7DCA0CAA22B8DB1B13B879254127FBE601`.
- Comando final de compilación: `flutter build windows --release --no-pub --build-name=1.8.1 --build-number=26 --dart-define=SUelosAR_MAPLIBRE_NATIVE=true`; código 0.
- Ejecutable: versión de archivo y producto `1.8.1+26`; SHA-256 `4E51B0FE636DAE1CAC6E31FBA79CCAEB0D777D3A68CE2E7E699E11F51A0F3978`.
- Instalador de build: `Generated-Installer\SuelosAR-Setup-1.8.1+26.exe`.
- Asset con nombre de distribución: `GitHub-Release-Assets\SuelosAR-Setup-1.8.1.exe`, 701.103.131 bytes, SHA-256 `B63B18BB390B668403DAE5B5C9AA0783A8AEC3B8128161EF557C420AA2B3016D`.
- Sidecar `SuelosAR-Setup-1.8.1.exe.sha256`: su contenido se verificó contra ese SHA y nombre de archivo.
- Authenticode del instalador: **NotSigned**.
- Metadata e inventario: `Internal-QA\release-metadata.json`, `source-snapshot.sha256.tsv`, `installed-release-inventory.sha256.tsv`. El bundle registrado contiene 436 archivos / 808.781.768 bytes; incluye MapLibre Native, PDFium, helper y seis archivos PMTiles.
- El build no usó configuración privada ni habilitó `SUelosAR_UPDATE_STAGING_QA`. La comprobación del binario encontró GitHub API de producción y no encontró las cadenas/endpoint de staging evaluados.

El instalador público 1.8.0 usado como origen fue `D:\SuelosAR-HyperV-QA\Installers\SuelosAR-Setup-1.8.0.exe`, 700.936.729 bytes, SHA-256 `2149C392FFC3809E082730E0CC946C9FFD3C0C0661307CF4A4AE2450D77C882B`. Su sidecar se verificó antes de transferirlo. La propuesta de publicación está en `Internal-QA\release-notes-es.md` (tag propuesto `v1.8.1`); no se creó tag.

## Construcción y validación automatizada

Todos los logs mencionados se preservan en el directorio de evidencia.

| Comando / intento | Resultado |
|---|---|
| Build Release inicial, comando indicado arriba | código 1; caché CMake copiada apuntaba al snapshot anterior. `windows-build.log` / `.meta.txt`. |
| Reintento de build | código 1; cachés CMake anidadas conservaban rutas del snapshot anterior. `windows-build-retry-02.log` / `.meta.txt`; 325,86 s. |
| Corrección CMake de prefijo con el CMake de Visual Studio | código 0; se dejó el prefijo de instalación en el bundle del build candidato, no en Program Files del host. `cmake-prefix-correction.log` / `.meta.txt`. |
| Build Release final | código 0; 36,57 s. `windows-build-retry-03.log` / `.meta.txt`. |
| Primera invocación del empaquetador Inno Setup | no llegó a compilar: excepción de preflight porque no encontró `ISCC.exe` en PATH; sin código de salida nativo registrado. |
| Empaquetador con ruta explícita a Inno Setup 7 | código 0; 107,05 s. `installer-build-retry-01.log` / `.meta.txt`. |
| Pruebas enfocadas de updater, manifiesto, ZIP y configuración Windows (seis archivos) | código 0; 115 pasaron. `focused-tests.log` / `.meta.txt`. |
| Test QA de selección/descarga diferencial con servicio de staging de prueba | código 0; 1 pasó. Es una prueba de servicio, no una ejecución del cliente del binario de producción ni del worker en la VM. `qa-staging-client-targeted.log` / `.meta.txt`. |
| Suite completa `flutter test --no-pub` | código 0; **562 pasaron, 1 omitida, 0 fallaron**, 76,19 s, sin timeout. Incluyó el test Home que antes se había atascado. `full-suite-final.log` / `.meta.txt`. |
| `flutter analyze --no-pub` | código 0; sin problemas. `analyze-final.log` / `.meta.txt`. |
| Format check de todo `lib test` con `--output=none --set-exit-if-changed` | código 1 por 32 archivos ya no formateados uniformemente; no escribió cambios. `format-final.log` / `.meta.txt`. |
| Format check de los 10 archivos Dart de updater involucrados | código 0, sin archivos por reformatear. `format-updater-final.log` / `.meta.txt`. |
| `git diff --check` | código 0. `git-diff-check.log` / `.meta.txt`. |

La suite tuvo una ejecución anterior fallida (560 pasaron, 1 omitida y 2 errores por falta del fixture `.vscode/launch.json`). Se conservó. En el BuildSource de candidato se añadió ese fixture de prueba, y los dos tests específicos pasaron; luego la única suite final completa pasó. El archivo de fixture añadido y el ajuste de formato de un test están en la copia aislada de BuildSource, no en la fuente canónica. No se ocultó ni reemplazó la evidencia anterior.

## QA real de instalación en Hyper-V

Se usó solo la VM `SuelosAR-Windows-QA`; no se instaló nada en el host ni se usó VMConnect. La razón para iniciar Hyper-V fue comprobar una migración Inno Setup real sobre Windows, que las pruebas Flutter no pueden demostrar.

1. Se creó el checkpoint de seguridad `SuelosAR-Windows-QA-Pre181FinalReleaseValidation-20261116` (ID `822dc101-ead4-435a-946d-c40f6e3c7e47`) que preservó el estado previo. Para la prueba se restauró el checkpoint de Windows limpio y activado `SuelosAR-Windows-QA-PreMigration-Activated-20261115`; no se alteró activación.
2. Se transfirieron los dos instaladores y sidecars por PowerShell Direct. Los hashes de origen y destino coincidieron; transferencia código 0.
3. Instalación de 1.8.0: `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-`, código 0. Quedó `1.8.0+25` en `C:\Program Files\SuelosAR`.
4. Actualización con Setup 1.8.1: mismo modo de instalación, código 0. Versión, ejecutable, carpeta y clave de desinstalación quedaron en `1.8.1+26`; estaban presentes MapLibre Native, PDFium, helper y seis PMTiles. Logs del host: `guest-install-180.log`, `guest-upgrade-180-to-181.log`; logs Inno completos: `inno-setup-180-guest.log`, `inno-setup-181-guest.log`.
5. Se inició el ejecutable en la VM para generar el manifiesto local. La sesión remota no proporcionó ventana visible: handle/título de ventana vacíos. No se considera una validación visual de GIS.
6. Manifiesto generado en `%LOCALAPPDATA%\SuelosAR\Manifests\installation-manifest.json`: versión 1.8.1/build 26, schema 1, renderer MapLibre Native, 436 entradas (432 administradas, 4 no administradas). Hash del manifiesto `A76CD65C5F4FD9881CF03D717407A586F5A46DCC63DBB9B0FBE76F200C686E9A`. Recalcular tamaños y SHA-256 contra los archivos instalados dio 0 faltantes, 0 diferencias de tamaño, 0 diferencias de hash y 0 referencias a rutas de datos de usuario. Validación corregida: PASS, `guest-manifest-inventory-revalidation.json`.
7. La primera pasada de ese validador usó por error el campo `size_bytes`; falló sus 432 comparaciones. La serialización real usa `size`; se corrigió solo el validador de QA, se retuvo el resultado previo y la verificación corregida independiente pasó. No fue un fallo del manifiesto.
8. El perfil pre-migración no tenía favoritos ni preferencias de usuario sembradas. Por eso no se probó preservación de datos personalizados. Tampoco se comprobó visualmente GIS, mapas offline, catálogo, PDF, etiquetas, selección de polígonos o diálogo Vulkan; no hay captura de pantalla.

Al finalizar, la VM se restauró al checkpoint de seguridad previo a la prueba, se inició y se verificó mediante PowerShell Direct: SuelosAR `1.8.2+27`, manifiesto preexistente SHA-256 `6895AAA240EBD6F3D4C2418C127AFB3FB2325D217E14EA2C4D00395FE5189C82`, 57,65 GB libres. El checkpoint posterior con el resultado 1.8.1 también se conservó; no se borró ninguno. La restauración está registrada en `vm-return-to-original-state.log` (código 0).

## Compatibilidad del actualizador diferencial y blockers

Este candidato es un binario distinto reconstruido desde el snapshot de 1.8.1+26; **no es el antiguo instalador 1.8.1+26 ni se lo presenta como ese artefacto original**. Conserva el Setup completo y genera manifiesto local, pero la evidencia de esta validación no demuestra que desde la interfaz normal el binario consulte staging, compare manifiestos remotos, seleccione y descargue el ZIP diferencial, verifique el paquete e invoque correctamente el worker. El test de servicio QA prueba una parte aislada; el binario de release se compiló deliberadamente sin el endpoint/flag QA, y no se hizo una prueba UI-worker de punta a punta. Tampoco se validó un release remoto 1.8.2+27 a través del flujo público.

Otros blockers para autorizar publicación:

- No se vio el GIS funcionando dentro de la VM. La copia de fuente usada en el candidato no contiene `lib/gis/engine/gis_renderer_selection.dart` ni `lib/gis/windows_vulkan_fallback_notice.dart`; por tanto este candidato no incorpora el fallback Vulkan y aviso visual documentados posteriormente. Esto deja sin resolver el riesgo de carga GIS en Hyper-V.
- No se probaron datos reales de usuario preservados durante la migración ni recuperación ante instalación dañada.
- Setup sin firma Authenticode; la prueba en VM no valida la experiencia de Smart App Control/Defender en equipos de usuarios.
- El test de staging fue de servicio, no prueba que la UI normal y el worker transaccional completan el ciclo.
- No se publicó ningún artefacto ni se cambió ningún tag.

El directorio de assets contiene únicamente Setup y sidecar, pero debe considerarse **candidato interno, no listo para adjuntar/publicar**. Antes de publicar hace falta, como mínimo, resolver qué cliente diferencial debe traer 1.8.1, probarlo mediante la interfaz y worker contra un paquete de staging real, y validar el arranque/GIS en Windows con el fallback Vulkan correspondiente. No se recomienda preparar otra instalación de origen hasta confirmar ese flujo en el ejecutable que realmente se probará.

