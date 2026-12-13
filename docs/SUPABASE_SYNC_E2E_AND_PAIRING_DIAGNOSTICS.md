# Diagnóstico de vinculación y E2E de Supabase

## Estado protegido

Inventario revisado el 26/11/2026: `Pixel_10_Pro` (API 37, 2 GiB, 4 CPU)
estaba activo en `emulator-5554`; `Pixel_Tablet` (API 35, 2 GiB, 4 CPU) es un
perfil existente e independiente, apagado; `CUENTAS_DE_FATI` (API 37, 3 GiB,
8 CPU) también existe, pero no se lo seleccionó para no intervenir en un perfil
con nombre de otra cuenta. Los tres conservan su `userdata-qemu.img`; no se
creó, borró ni limpió ningún AVD. El paquete SuelosAR no estaba instalado en el
AVD activo cuando se inspeccionó.

El E2E opt-in está en `integration_test/supabase_sync_e2e_test.dart`. Debe
ejecutarse mediante `tool/run_supabase_sync_e2e.ps1`, nunca con `flutter drive`
directamente contra el AVD que conserva el perfil del usuario.

El script abre una segunda instancia del AVD existente `Pixel_10_Pro` en modo
`-read-only`, puerto 5556, y apunta Flutter exclusivamente a `emulator-5556`.
La instancia canónica `emulator-5554` no recibe instalación, actualización,
`clear-data`, desinstalación ni comandos de sincronización. Al terminar se mata
solo la instancia de prueba; su overlay no se guarda. El script compara que el
AVD canónico siga vivo y que la ruta del paquete `ar.com.suelosar` no haya
cambiado.

No se debe usar `adb uninstall`, `pm clear`, `flutter clean` ni `flutter drive`
contra el serial canónico. El harness exige una sesión anónima, cola vacía,
almacenamientos locales de marcadores/mediciones/favoritos vacíos y un grupo
remoto que contenga únicamente el dispositivo de prueba. Si una guarda falla,
no crea datos. El harness crea marcadores con identificadores `SYNC-E2E`, los
guarda mediante `SyncAwareLocalRepository`, comprueba las filas por REST
autenticado y los elimina usando tombstones normales. Esos tombstones de prueba
permanecen en la cuenta anónima aislada para respetar la semántica de sync; no
son datos del Xiaomi.

Para ejecutarlo desde la raíz del repositorio:

```powershell
powershell -ExecutionPolicy Bypass -File tool/run_supabase_sync_e2e.ps1
```

Requiere que el AVD existente `Pixel_10_Pro` esté abierto como `emulator-5554`,
que `emulator-5556` esté libre y que exista `.vscode/supabase.test.env.json`
apuntando a Supabase local en el puerto 54321 (desde Android Emulator, usar el
host puente `10.0.2.2`). El runner rechaza `*.supabase.co` y cualquier otro
endpoint remoto antes de arrancar procesos. No crear ese archivo copiando los
defines de producción. El script no muestra el contenido del archivo. No usar
`flutter drive` por separado: su ciclo de integración puede retirar el paquete
de prueba al finalizar y perder la sesión local de ese perfil.

Este runner actual valida sincronización real de un solo dispositivo y no es
una prueba E2E de emparejamiento entre dos identidades. Un clon `-read-only` del
mismo AVD no debe contarse como un segundo dispositivo independiente, porque
puede heredar su identidad local. Para una futura prueba de dos dispositivos,
usar perfiles distintos (por ejemplo `Pixel_10_Pro` y el AVD ya existente
`Pixel_Tablet`) y una instancia de Supabase de pruebas confirmada.

## Diagnóstico PostgREST

Los errores RPC de vinculación conservan `code`, `message`, `details` y `hint`
en un evento `Supabase pairing RPC failed` y en la preferencia local
`sync.pairing.last_rpc_diagnostic`. El panel Configuración → Sincronización →
Avanzado muestra el último diagnóstico. Los campos se acotan a 1200 caracteres
y se redactan JWT, Bearer tokens, claves Supabase y valores etiquetados como
`access_token`, `refresh_token`, `api_key`, `password` o `authorization`.
El texto amigable de la interfaz puede seguir siendo genérico, pero ya no
reemplaza la evidencia técnica.

## Orden de inicialización

`main` inicia `SyncBootstrap.start()` sin bloquear la primera pantalla. Las
pantallas pueden iniciar `DevicePairingService` durante ese mismo intervalo.
Antes, el servicio consultaba `auth.currentUser` antes de esperar el bootstrap;
si todavía no había sesión, devolvía sin registrar el dispositivo. El servicio
de pairing de producción ahora espera la misma operación compartida de
`SyncBootstrap.start()` antes de resolver el backend y registrar el UUID. La
operación de bootstrap es single-flight y registra antes de iniciar el
coordinador. Un test verifica que no se llame al registro antes de completar la
señal de disponibilidad. Esto corrige una carrera reproducible en el código,
pero no demuestra que fuera la causa del Xiaomi.

La migración incluye errores explícitos `device identity already registered`
(mismo UUID ligado a otro `auth.uid()`) y
`authentication already registered to another device` (reactivación con otra
identidad/dispositivo). Son hipótesis para el caso Xiaomi hasta obtener el RPC
original; no se ejecutaron ni modificaron migraciones o RLS.

## Simulación de dos identidades (no es Supabase E2E)

Ejecutar:

```powershell
flutter test test/two_device_sync_simulation_test.dart
```

La prueba usa el `DevicePairingService`, `SyncEngine`, `PersistentSyncQueue` y
`SyncCoordinator` reales con dos UUID, dos identidades auth sintéticas, grupos
locales separados, claves de cola distintas y workers independientes. Un
backend falso implementa `DevicePairingBackend` y `SyncBackendAdapter` para
simular registro, token de un solo uso, conflicto de identidad, grupo
compartido, upsert por UUID, tombstone, transporte temporalmente caído y
respuesta perdida después del commit. El test reconstruye cada identidad desde
preferencias y reconstruye workers con colas pendientes; comprueba alta A→B,
actualización B→A, baja A→B, reintento, idempotencia, una fila por UUID y colas
vacías al confirmar.

La capa de servidor, autenticación, RLS, PostgREST y almacenamiento remoto es
simulada, no ejecuta migraciones ni requests de red. El merge local de este test
usa un store aislado por identidad para permitir dos perfiles en un mismo
proceso; no sustituye una prueba de `SyncLocalMergeStore` en dos procesos ni la
E2E real en emuladores. Este resultado valida el protocolo y las colas del
cliente contra el contrato simulado, no el comportamiento de Supabase.

Las respuestas RPC que incluyan un objeto de error también conservan sus
campos del servidor. Los errores inesperados del cliente/transporte quedan
marcados como `CLIENT_ERROR` con tipo y mensaje redactados; las respuestas con
estructura inválida se identifican como `INVALID_RPC_RESPONSE`. El runner
guarda la salida del emulador en logs únicos bajo `%TEMP%` y sondea `adb` sin
confundir el estado normal "device not found" durante el arranque con una
terminación del script.

El Xiaomi 2312DRA50G con SuelosAR 1.8.1+28 informó
`No se pudo completar la vinculación`, 11 operaciones pendientes y
`Error de inicialización`. Esa versión no incluye necesariamente este nuevo
diagnóstico, así que no se puede recuperar retrospectivamente el error
PostgREST original. No sincronizar ni reintentar la cola del Xiaomi mientras
contenga operaciones no clasificadas como datos de prueba.

En la revisión del 26/11/2026, el runner llegó a iniciar el sondeo del segundo
serial, pero la primera versión trató el estado transitorio de ADB como error y
abortó antes de `flutter drive`. Se corrigió el sondeo y se validó la sintaxis;
el reintento del arranque aislado fue bloqueado por la política de ejecución del
entorno. Por lo tanto, en esta revisión no se hicieron nuevas escrituras en
Supabase ni se repitió el E2E real. El resultado E2E exitoso anterior (6 altas,
2 actualizaciones, 6 bajas, cola vacía y sin duplicados) sigue siendo evidencia
de la ejecución previa, no de una repetición posterior a estos cambios.

El archivo local de defines apunta a un endpoint Supabase hospedado, no a un
servidor local; no se realizaron mutaciones contra ese endpoint en esta
revisión porque no hay evidencia de que sea un proyecto exclusivo de pruebas.
No está disponible Supabase CLI y Docker no tiene un daemon activo. Por eso no
se puede levantar la alternativa local real en esta sesión; el runner seguro
queda preparado para rechazar el endpoint hospedado hasta que el backend local
esté instalado y ejecutándose. Además, el entorno bloqueó el lanzamiento del
segundo AVD. Por estos motivos no se pudo ejecutar la validación E2E de dos
dispositivos en esta sesión.

El intento inicial del runner no encontró `emulator-5556` en ADB. La política
del entorno rechazó después el lanzamiento explícito del proceso del emulador
(`Start-Process`, "blocked by policy"); no se probó otro mecanismo de arranque.
La evidencia actual no permite atribuir el fallo a la configuración del AVD o a
un problema de virtualización: el segundo emulador no llegó a ejecutar Android.

Para reproducir de forma controlada en un build con este diagnóstico:

1. Usar el runner protegido de arriba en el AVD de prueba; comprobar que la
   cola y los modelos locales están vacíos.
2. Ejecutar `flutter test test/supabase_device_pairing_backend_test.dart
   test/device_pairing_service_test.dart test/sync_phase3_test.dart` para
   simular `P0001`, rechazo temporal, indisponibilidad y recuperación.
3. Si se investiga el Xiaomi tras distribuir un build con el diagnóstico,
   abrir Configuración → Sincronización → Avanzado y copiar solo el bloque
   “Último diagnóstico PostgREST de vinculación”. No pulsar “Sincronizar ahora”,
   “Reintentar fallos” ni “Limpiar cola”.
4. Comparar RPC, código, mensaje, detalles y hint. No compartir tokens, claves ni
   el UUID completo del dispositivo.

## Comparación con `1827b252`

`1827b252` registra el dispositivo antes de iniciar el coordinador. La prueba
de servicio confirma el orden y la recuperación con un backend falso; el E2E
opcional comprueba el `register_sync_device` real en una identidad anónima
aislada. El Xiaomi 1.8.1+28 no se usa en esos tests y su fallo no se considera
resuelto por el éxito del emulador.
