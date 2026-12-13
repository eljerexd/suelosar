# Preparación de QA manual del actualizador diferencial — 16/11/2026

## Resultado y alcance

La VM contiene una **variante QA identificada** de SuelosAR `1.8.1+26`, con el cliente diferencial, y staging local `1.8.2+27` configurado. El acceso normal de actualización de esta build apunta al endpoint QA por una definición de compilación; el endpoint oficial de producción no cambió. El delta se generó contra el manifiesto creado por la instalación real de origen y sus hashes se verificaron.

No se buscó una actualización desde la interfaz, no se descargó desde la aplicación ni se inició el helper/worker de aplicación. Por eso la transición sigue **pendiente de la prueba manual del usuario**. La sesión `SuelosARQA` aparece desconectada (`query user`, ID 2, estado `Desc`); no pude dejar el escritorio visible sin usar VMConnect/automatización gráfica, mecanismo que ya se indicó no utilizar. La VM permanece encendida y las tres opciones están en el escritorio del usuario para su próximo inicio de sesión.

## Repositorio y preservación

- Repositorio canónico: `C:\Users\jerem\suelosar`, rama `main`, HEAD `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`.
- Ya había cambios modificados y no rastreados en el árbol de trabajo, incluidos Córdoba, MapLibre, el actualizador diferencial y reportes. No se descartaron ni reescribieron. En este cierre solo se agrega este informe; no se editaron fuentes de aplicación, Android, dependencias ni configuración del updater en producción.
- Se preservaron los checkpoints, candidatos y pruebas anteriores. No hubo commit, push, tag, publicación ni instalación en el host.

## Incompatibilidad del binario original y build QA

El Setup original disponible de `1.8.1+26` (`D:\SuelosAR-HyperV-QA\Installers\SuelosAR-Setup-1.8.1+26-sanitized-QA-20261115.exe`) tiene SHA-256 `ba46563db55ab42535db60e8910b435dea017338fbf0f8cb831664e63681dbe3` y no contiene la nueva ruta diferencial. El snapshot de código asociado tampoco tenía `WindowsDifferentialManifest`, `_discoverDifferential` ni selección/descarga del ZIP. Ese binario no se alteró ni se presentó como compatible.

Para la prueba se creó desde el snapshot aislado `D:\SuelosAR-HyperV-QA\BuildSources\1.8.1+26-differential-transition-QA-20261116`, verificado por el manifiesto de copia (1.565 archivos; SHA-256 del manifiesto `74AC8AA77A7B3C9D4CD4728FAAD4DC5087EB88E79F52472A8D30CF2749B0A7E67E`). Es una **build QA, no el binario original ni una candidata publicable**: conserva la identidad de producto y versión `1.8.1+26`, muestra la marca `QA STAGING`, y define `SUelosAR_UPDATE_STAGING_QA=true` junto con el endpoint loopback. En producción, si el define no está activo, continúa el endpoint oficial de GitHub.

Build de la aplicación:

```text
flutter build windows --release --no-pub --build-name=1.8.1 --build-number=26 --dart-define=SUelosAR_MAPLIBRE_NATIVE=true --dart-define=SUelosAR_UPDATE_STAGING_QA=true --dart-define=SUelosAR_UPDATE_STAGING_LATEST_URL=https://127.0.0.1:38443/repos/eljerexd/Web-SuelosAR/releases/latest
Exit code: 0
```

El Setup QA se generó con `powershell.exe -NoProfile -File tool/build_windows_installer.ps1 ...` (sin `ExecutionPolicy Bypass`), exit code 0. La build tuvo 436 archivos de Release. Identidades principales:

| Elemento | Tamaño | SHA-256 |
|---|---:|---|
| Setup QA origen `1.8.1+26` | 701.108.993 B | `4AE3238A1C3F55E04687116C2EB439C42136304BDC124DC836F9CAB5C6804823` |
| `suelosar.exe` QA instalado | 897.536 B | `88C4C8FB46C723E08D26A6D3E20EFB1961EB6240F18BEF80E71CDA1D57D4CA62` |
| Setup completo destino `1.8.2+27` | 701.104.121 B | `B5291BB4317F5FA4FD45396D59DBF13DE22FE32F68EC4D7057A7E4B877454E19` |
| Manifiesto local real origen | 109.215 B | `643CAB328C0C37774DAD8DD989556E1D38BE3BB3030951ADAFAA49FF780B1F3D` |
| Manifiesto diferencial destino | 112.062 B | `F5929C1B01094FD71EA1B75502DF20F5F594C593A5A74EC20A1B122B667521EF` |
| ZIP diferencial destino | 9.157.787 B | `22CB4BF4ED57B25B9E46C877EA5B63ED8180F38B1093C4271950B64A0200B9D6` |

El Setup QA de origen se instaló sobre el checkpoint verificado `1.8.1+26`, no se cambió el número de una instalación `1.8.2`. Tras instalar, el primer inicio lanzado desde PowerShell Direct en la sesión 0 no pudo crear la superficie gráfica (errores de contexto EGL/Direct Manipulation); aun así generó el manifiesto. La aplicación quedó cerrada. No se reintentó abrirla en esa sesión ni se ejecutó el worker.

La validación independiente de la instalación cotejó el manifiesto generado con `C:\Program Files\SuelosAR`: **432/432 archivos administrados coincidieron** en tamaño y SHA-256; cero faltantes o discrepancias. Los detalles están en `D:\SuelosAR-HyperV-QA\Evidence\ManualDifferentialTest-20261116\source-inventory-validation.json`.

## Destino diferencial construido contra ese origen

Comando usado desde el snapshot QA:

```text
dart --packages=.dart_tool/package_config.json tool/build_windows_differential_package.dart --baseline-manifest=<manifiesto local QA real> --target-dir=<Release 1.8.2+27 final-hardened> --output-dir=<Delta-from-QA-1.8.1+26 nuevo> --version=1.8.2+27 --renderer=maplibre-native
Exit code: 0; elapsed 33,76 s
```

Resultado: base `1.8.1+26`, destino `1.8.2+27`, **0 agregados, 11 modificados, 0 eliminados y 421 sin cambios**. El manifiesto remoto declara el SHA exacto del manifiesto de origen como base. El ZIP se inspeccionó con `WindowsDifferentialZipPreflight`, se decodificó con verificación CRC y se cotejaron tamaño/SHA de las 11 entradas: exit code 0. Log y script reproducible: `D:\SuelosAR-HyperV-QA\Evidence\ManualDifferentialTest-20261116\actual-package-zip-preflight.log` y `validate-package-preflight.dart`.

## Prueba del cliente diferencial antes de preparar el origen

El QA test `WindowsUpdateService QA staging client selects and verifies a differential download` terminó con exit code 0. Usó la misma ruta de servicio que consume la interfaz normal y verificó: release estable `v1.8.2+27`, comparación con `1.8.1+26`, selección del asset ZIP, descarga, SHA-256, preflight y staging. Log: `qa-staging-client-test-final.log`.

La aplicación normal construye `WindowsUpdateIndicatorController.forWindows()` con `WindowsUpdateService`; el `checkForUpdates()` manual usa el endpoint QA de esta build. El servicio selecciona el paquete diferencial después de comprobar manifiesto, baseline, SHA y renderer. Al confirmar desde la interfaz, `launchInstaller()` entra en `_startDifferentialLifecycle` y prepara/ejecuta el helper diferencial. **No se ejecutó esa última etapa en esta tarea**, conforme a la instrucción de dejar la aplicación y el worker sin iniciar. El Setup QA instala el helper y el manifiesto lo incluye.

La build QA omite únicamente la consulta automática al iniciar para no empezar una búsqueda sin acción del usuario; el control de búsqueda manual sigue activo. No se desactivó TLS ni se debilitó una validación. La prueba unitaria del cliente usa un `MockClient`; la prueba real del endpoint se validó desde Windows/.NET y mediante el launcher QA, no desde una sesión gráfica de Flutter.

## Staging HTTPS y accesos directos

- Endpoint: `https://127.0.0.1:38443/repos/eljerexd/Web-SuelosAR/releases/latest`.
- Servidor compilado `staging-server.exe`, ligado únicamente a loopback. Mantiene `Logs\staging-http.jsonl` con hora, método, ruta, estado, bytes y duración. No registra secretos.
- Certificado de prueba instalado solo en la VM: SAN IP `127.0.0.1`, SHA/huella `68D9121DC61D0DF3B0108318DD1F2CF7FBA072F3`, vence `2026-12-31`. Confianza en `LocalMachine\Root`; binding HTTP.sys `127.0.0.1:38443`. El adaptador de red invitado permanece desconectado; no hay exposición a Internet.
- GET real al endpoint de release respondió HTTP 200 con seis assets. Manifiesto: HTTP 200, 112.062 B. HEAD del ZIP: HTTP 200, 9.157.787 B. GET de prueba del ZIP: SHA `22cb4bf4…0200b9d6`, coincide con el manifiesto; log `staging-http.jsonl`. No fue una descarga iniciada por la app.
- El Setup completo aparece en metadata para satisfacer el formato del cliente, pero su binario de descarga en staging devuelve HTTP 410 intencionalmente. El flujo correcto debe elegir el ZIP; si la UI ofrece el Setup, el usuario debe cancelar. El Setup completo sí está disponible localmente como recuperación.
- `qa-launcher.exe --verify-only` terminó con exit code 0: revisó el origen, manifiesto, release, manifiesto remoto, hashes/size del paquete y disponibilidad HTTP, y **no abrió** SuelosAR. Hash del launcher: `1327157247AE870B7AB34F9B9DB81910D4804E40AE193CBFA4FB384D6D3C17F3`. El launcher real ejecuta esas comprobaciones, inicia staging si falta y abre la aplicación sin lanzar una búsqueda automática.
- Se verificaron los destinos de los accesos directos en `C:\Users\SuelosARQA\Desktop`: `SuelosAR - PRUEBA ACTUALIZACIÓN DIFERENCIAL`, `SuelosAR - VER ESTADO DE PRUEBA` y `SuelosAR - RECUPERACIÓN 1.8.1+26`. El último abre instrucciones, no hace rollback automático.

En la primera iteración se probó un acceso mediante PowerShell `.ps1`, pero Windows bloqueó la ejecución según su política local. No se usó ni se intentó `ExecutionPolicy Bypass`; esos scripts temporales se retiraron. Se reemplazó por utilidades QA compiladas y se probó el modo `--verify-only`.

## Archivos y recuperación

Árbol del invitado: `C:\Users\Public\Documents\SuelosAR-ManualDifferentialTest-20261116\`, separado en `Source-1.8.1+26-QA`, `Target-1.8.2+27`, `Staging`, `Manifests`, `Checksums`, `Logs`, `Evidence`, `Recovery` e `Instructions`. El Setup de origen, Setup de destino, ZIP, manifiestos, metadata y sidecars están copiados allí; se volvieron a cotejar hashes después de transferir.

Checkpoints preservados relevantes:

- Estado original previo al Setup QA: `SuelosAR-Windows-QA-ManualDiff-PreQAOriginInstall-20261116`, ID `4cf0523a-448e-43c8-8d9c-924aa7dcdb2a`.
- Preparación final exacta: `SuelosAR-Windows-QA-ManualDiff-Ready-Final-20261116`, ID `c912a58b-d976-4d7e-bb54-10f5e711fd87`.
- También se conserva `SuelosAR-Windows-QA-Validated-1.8.1+26-20261115`, ID `2f99fd8c-f60b-4788-a7ad-ea70932c4511`, y todos los checkpoints previos.

Para recuperar, primero cerrar SuelosAR. La recuperación recomendada tras probar es restaurar el checkpoint final de preparación si se quiere volver a la build QA `1.8.1+26`, o el checkpoint previo al Setup QA para volver al estado anterior. Restaurar reemplaza el estado completo de la VM; no se hizo ningún rollback en este trabajo.

Los registros del servidor están en `Logs\staging-http.jsonl`; los chequeos del launcher en `Logs\manual-launch-check.jsonl` y `Logs\launcher-preflight.json`. La aplicación guarda la descarga/estado en `%LOCALAPPDATA%\SuelosAR\Updates`; el helper escribe `differential-update.log`, `rollback\journal.tsv` y `rollback\transaction.state` allí cuando se ejecute la transición. Esos últimos registros aún no existen porque no se inició la actualización.

## Limitaciones pendientes

1. El acceso interactivo al escritorio no está conectado: `SuelosARQA`, sesión 2, figura `Desc`. No puedo afirmar que el escritorio esté visible ni iniciar sesión automáticamente; el usuario deberá conectar/iniciar sesión en la VM para usar los accesos directos.
2. No se abrió la aplicación en una sesión interactiva ni se probó visualmente el indicador. El primer intento de inicio ocurrió en sesión 0 y falló por falta de superficie gráfica. El usuario debe confirmar el inicio normal en su escritorio.
3. No se ejecutó la búsqueda desde la UI, la descarga desde SuelosAR, el consentimiento UAC, el helper/worker, la transacción, rollback tras fallo ni la validación posterior en `1.8.2+27`. La prueba manual sigue pendiente.
4. El staging y la build QA son solo para esta VM. La variante QA no debe publicarse ni confundirse con el Setup original `1.8.1+26`.

La VM está encendida, en `1.8.1+26` QA, con la app cerrada, staging HTTPS activo, artefactos disponibles, hashes comprobados y checkpoint final creado. **No se declara probada ni validada la transición diferencial.**

`ENTORNO HYPER-V PREPARADO — PENDIENTE PRUEBA MANUAL DEL USUARIO`
