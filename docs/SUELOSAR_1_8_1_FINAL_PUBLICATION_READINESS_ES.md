# SuelosAR 1.8.1 — estado final de publicación

Fecha: 17/11/2026  
Dictamen: NO LISTA PARA PUBLICAR 1.8.1

## Resumen

Se generó desde el BuildSource actual un Setup Release 1.8.1+26, se verificó su identidad y se instaló dentro de la VM QA mediante PowerShell Direct. El manifiesto creado en el primer inicio coincide con los 436 archivos instalados: 432 administrados, 4 no administrados, cero faltantes y cero discrepancias de tamaño o SHA-256. El ejecutable y data/app.so instalados coinciden con los artefactos construidos.

Esto confirma el empaquetado, la instalación sobre una instalación SuelosAR existente y la generación/verificación del manifiesto. No valida la transición desde una instalación limpia de 1.8.0 con este binario, la actualización diferencial iniciada desde la interfaz normal, la representación visible del GIS, ni el fallback Vulkan en pantalla. Por los criterios explícitos de aceptación, no se debe publicar todavía.

## Repositorio y preservación

- Repositorio: C:\Users\jerem\suelosar
- Rama: main
- HEAD: 7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca
- El repositorio ya tenía numerosos cambios modificados y sin seguimiento, incluidos trabajos de Córdoba y del actualizador. Se conservaron; no se cambiaron ramas ni se ejecutaron reset, clean, commit, push, merge, tag o publicación.
- pubspec.yaml del repositorio continúa en 1.8.2+27. Solo el BuildSource aislado de esta candidata usa 1.8.1+26.
- No se modificó el repositorio de distribución eljerexd/Web-SuelosAR ni se publicó ningún artefacto.
- La consulta previa de Releases indicó que la última versión pública era 1.8.0 y no había un Release publicado v1.8.1.

## Código y BuildSource

La candidata se copió desde el estado actual de main, incluyendo archivos modificados y no seguidos necesarios para actualizar Windows y seleccionar el renderer. Se excluyeron salidas generadas, cachés, configuración privada del IDE, archivos efímeros de Flutter, logs locales y claves/certificados privados. No se copió .vscode/supabase.env.json ni se usó ninguna credencial en el build.

- BuildSource: D:\SuelosAR-HyperV-QA\Candidates\1.8.1-Release-Candidate-Final-20261116-2348\BuildSource
- pubspec.yaml: versión 1.8.1+26.
- Inventario reproducible del snapshot: 1.513 archivos; 4.858.598.026 bytes.
- Manifiesto SHA-256 del snapshot: D:\SuelosAR-HyperV-QA\Evidence\1.8.1-Release-Candidate-Final-20261116-2348\source-snapshot.sha256.tsv
- SHA-256 del manifiesto: 4a007d2c235f467e7874be715e0e6e04177bd509fd2d7621cf2ee657341b6a5a

El binario contiene el cliente de actualización diferencial compilado: el app.so extraído de la instalación real coincide con el construido y expone literales del protocolo como differential-update, SuelosAR-Differential, minimum_supported_baseline e installation-manifest. El paquete también incluye suelosar_update_helper.exe. Esta evidencia demuestra presencia en el binario; no demuestra que el flujo completo de actualización funcione desde la interfaz.

Cambio acotado del servicio Windows: el paquete diferencial ahora puede reutilizar el helper local cuando el inventario de destino confirma exactamente su tamaño y SHA-256; si el ZIP contiene helper, este debe ser el archivo ejecutable declarado. Esto permite delta con helper sin cambios y mantiene la verificación de integridad. Se agregó configuración de endpoint de staging solo por dart-define y pruebas que impiden que el build oficial habilite accidentalmente ese endpoint o permita el fallback al Setup durante el test estricto.

## Build y artefactos

Comando Flutter: flutter build windows --release --no-pub --build-name=1.8.1 --build-number=26 --dart-define=SUelosAR_MAPLIBRE_NATIVE=true  
Inicio: 17/11/2026 00:18:04 -03; fin: 00:29:03 -03; duración 658,81 s; exit code 0.

Comando Inno Setup 7.1.0: tool/build_windows_installer.ps1 con -IsccPath C:\Program Files\Inno Setup 7\ISCC.exe, salida PublicationAssets y Release dir del BuildSource.  
Inicio: 00:30:12 -03; fin: 00:31:22 -03; duración 70,66 s; exit code 0.

El compilador produjo inicialmente SuelosAR-Setup-1.8.1+26.exe. Ese resultado y su sidecar se conservaron como evidencia interna. El asset de publicación se copió, sin cambiar sus bytes, como SuelosAR-Setup-1.8.1.exe para corresponder al tag legacy propuesto v1.8.1 y a la selección exacta del cliente para tags sin build metadata. El FileVersion y ProductVersion internos siguen siendo 1.8.1+26.

Asset preparado:
D:\SuelosAR-HyperV-QA\Candidates\1.8.1-Release-Candidate-Final-20261116-2348\PublicationAssets\SuelosAR-Setup-1.8.1.exe

- Tamaño: 701.197.395 bytes.
- SHA-256: 09bbc7f27fe0dbf900fa9428464521a7cf9fddda85cf5aee1c2373929d913fa8
- Sidecar: SuelosAR-Setup-1.8.1.exe.sha256; coincide con el hash del Setup.
- Authenticode: NotSigned. El SHA-256 permite verificar integridad, no identidad del publicador.
- El inventario de ejecución tiene 436 archivos y 809.109.880 bytes. Está en PublicationAssets/runtime-inventory.sha256.tsv; SHA-256 del inventario: a72d3a88a866fbdd280b6026f2e5eaee8bd31114ac5c16ce45d72413ab9f96db.
- Release notes e información interna están en PublicationAssets/release-notes-es.md y release-metadata.json.

## QA automatizado

En el BuildSource final:

- flutter test --no-pub: exit 0; 576 aprobados, 0 fallidos, 1 omitido. Inicio 00:51:57 -03; fin 00:52:49 -03; 51,85 s; límite externo 480 s. Log: Evidence/1.8.1-Release-Candidate-Final-20261116-2348/full-suite-final-after-fix.stdout.log y metadata verificada en full-suite-final-after-fix.verified.meta.txt.
- El wrapper encontró stderr vacío y emitió un error no fatal al combinar los logs después de que Flutter terminó; el stdout completo y el exit code 0 se conservaron, y la metadata final se verificó por separado. No se repitió la suite.
- flutter analyze --no-pub: exit 0, sin hallazgos. Se conserva también el primer intento fallido (exit 1 por una variable local sin uso); se retiró esa variable y el análisis posterior pasó.
- Pruebas focalizadas de actualizador, manifiestos, ZIP, helper y configuración de staging: 87 aprobadas, exit 0.
- dart format --output=none --set-exit-if-changed sobre los cuatro archivos focalizados: exit 0, cero archivos cambiados.
- git diff --check: exit 0.
- Los tests de configuración staging también pasaron con los defines de prueba y sin ellos. El Setup de publicación se compiló sin SUelosAR_UPDATE_STAGING_BASE ni SUelosAR_UPDATE_REQUIRE_DIFFERENTIAL.

La suite completa es automática; no sustituye pruebas de la UI, Vulkan, MapLibre/FlutterMap ni Android real.

## Instalación en Hyper-V

Se usó solamente SuelosAR-Windows-QA mediante PowerShell Direct; no se usó VMConnect ni un dispositivo físico.

- Antes de tocar la VM se creó el checkpoint SuelosAR-Windows-QA-Pre181CandidateInstall-20261117, ID 7913d61b-01e6-44bd-9caa-282c8f60b831. Estado previo: 1.8.2+27. El checkpoint permanece conservado.
- SHA-256 del Setup antes y después de transferirlo al invitado: 09bbc7f27fe0dbf900fa9428464521a7cf9fddda85cf5aee1c2373929d913fa8.
- Instalación silenciosa del candidato en la VM: exit code 0; 17/11/2026 00:37:11–00:38:22 -06.
- Windows registró SuelosAR 1.8.1+26 en C:\Program Files\SuelosAR.
- El primer inicio real, ejecutado dentro de la sesión de escritorio 2, mantuvo el proceso activo y generó el manifiesto 1.8.1+26 con 436 entradas. Verificación independiente: 432 administradas, 4 no administradas, cero faltantes y cero discrepancias. SHA-256 del manifiesto: 68AD60C53B699EAA6F97047432B57F735EA234508A7CDC2FBA2149DD48F8A442.
- El app.so instalado tiene SHA-256 493178069EC395D5D3E1A715914AD4B195CDECCF77F89959F9A13B7E041FD3E4, igual al artefacto Release.
- De 36 archivos encontrados en los directorios locales de datos antes de instalar, 35 conservaron su hash. El manifiesto de instalación cambió intencionalmente de 1.8.2+27 a 1.8.1+26 durante el primer inicio; no hubo otros cambios ni faltantes. Esto no valida favoritos o preferencias creados mediante una interacción de usuario.
- Evidencia: Evidence/1.8.1-Release-Candidate-Final-20261116-2348/guest-install-1.8.1-rc.log, guest-installation-manifest-1.8.1+26.json, guest-installed-manifest-verification.json, guest-userdata-before.csv, guest-userdata-after-first-start.csv y guest-userdata-comparison.csv.
- La VM queda con 1.8.1+26 instalada y la aplicación lanzada en la sesión 2. Se quitó la tarea programada temporal creada para iniciar la app. El checkpoint permite volver al estado anterior si se necesita.

## Bloqueos de publicación

1. No se completó una actualización diferencial desde la interfaz normal. El Setup construido usa el endpoint estable de GitHub; la Release pública disponible sigue en 1.8.0 y no existe el destino 1.8.2+27 para descargar. Los tests y la presencia de código compilado no sustituyen la ejecución real de detección, descarga, SHA-256, preflight ZIP, staging, UAC, worker, journal committed y rollback. No se publicó ni se configuró un endpoint de staging en el binario distribuible.
2. No se pudo validar visualmente el GIS en Windows: PowerShell Direct permitió instalar, ejecutar y verificar archivos, pero no se obtuvo una ventana visible ni una captura de la VM. No está demostrado que Vulkan active el fallback, que FlutterMap termine de cargar, que aparezca el aviso rediseñado o que polígonos y capas funcionen.
3. Esta candidata se instaló sobre 1.8.2+27; no se repitió la migración exacta desde una instalación 1.8.0 usando este binario. El resultado anterior con otro candidato no acredita el contenido de este.
4. No se realizó una prueba visual/manual en Android ni una prueba de datos de usuario creados mediante la interfaz.
5. El Setup carece de firma Authenticode legítima.

No se debe subir esta candidata como Release final hasta cerrar los puntos 1 y 2 como mínimo, probar el Setup actual sobre el baseline 1.8.0 y revisar la limitación de firma según la política de distribución.

## Archivos de código modificados para esta integración

- lib/services/windows_update_service_io.dart
- test/services/windows_update_service_test.dart
- test/services/windows_update_staging_configuration_test.dart
- test/windows_build_configuration_test.dart
- Este informe: docs/SUELOSAR_1_8_1_FINAL_PUBLICATION_READINESS_ES.md

Los cambios previos y archivos de usuario ajenos a esta lista permanecen preservados. No se implementó una optimización GIS ni se modificó el renderer durante esta tarea. No hubo commit, push, tag ni publicación.

## Publicación propuesta (no creada)

- Repositorio de distribución: eljerexd/Web-SuelosAR
- Tag propuesto: v1.8.1
- Título: SuelosAR 1.8.1
- Asset único de transición: SuelosAR-Setup-1.8.1.exe y su sidecar SHA-256.
- No subir el Setup con sufijo +26 además del asset anterior; ese archivo se conserva bajo Internal-QA.