# Hosted Sync QA para Xiaomi

## Aislamiento

`hostedQa` sigue siendo la aplicación diagnóstica de solo lectura que ya está
instalada (`ar.com.suelosar.hostedqa`). No se cambia su entrypoint ni se
reemplaza su APK.

La nueva variante `hostedQaSync` usa el paquete separado
`ar.com.suelosar.hostedqasynctest`, el entrypoint
`lib/sync_hosted_qa_sync_main.dart` y un archivo de defines distinto. El código
rechaza el project ref de producción, exige HTTPS, comprueba que la URL
corresponda exactamente al ref QA y acepta únicamente una clave
`sb_publishable_`. Antes de tocar la red, la pantalla espera que el usuario
toque **Conectar al proyecto QA**. Esa acción crea/reutiliza una sesión Auth
anónima QA, registra el dispositivo y arranca el coordinador real.

No se incluye la URL, ref ni clave de ningún proyecto en el repositorio. Crear
`.vscode/supabase.hostedqa.env.json` solo después de tener un proyecto nuevo y
vacío. Formato local requerido:

```json
{
  "SUPABASE_URL": "https://<project-ref>.supabase.co",
  "SUPABASE_PUBLISHABLE_KEY": "sb_publishable_<key-del-proyecto-qa>",
  "SUPABASE_QA_PROJECT_REF": "<project-ref-de-20-caracteres>"
}
```

No usar la key `sb_secret_`, `service_role`, la configuración existente
`.vscode/supabase.env.json` ni datos personales. El nuevo archivo está ignorado
por Git.

## Crear el proyecto aislado

1. En el Dashboard de Supabase, crear un proyecto nuevo dentro de la
   organización del usuario. No importar ni restaurar la base productiva.
2. Anotar el project ref y la URL del proyecto. No compartir la contraseña de
   base de datos ni una clave `sb_secret_`.
3. En Auth, habilitar Anonymous Sign-Ins. Las sesiones anónimas usan el rol
   Postgres `authenticated`; no son lo mismo que la API key/rol `anon`.
4. Mantener el esquema `public` expuesto por Data API y revisar que no se hayan
   otorgado permisos directos a `anon` en las tablas de sincronización.
5. Guardar URL, project ref y publishable key localmente en el archivo JSON de
   arriba. El guard de build/app bloquea el ref productivo conocido y cualquier
   discrepancia URL/ref.

Supabase almacena los usuarios anónimos en `auth.users` y no ofrece limpieza
automática general para ellos. Usar exclusivamente este proyecto desechable de
QA y no reutilizar identidades ni datos reales.

## Esquema y contratos

Las cuatro migraciones locales, en orden, son:

1. `202607150001_sync_schema.sql`
2. `202607160001_device_pairing.sql`
3. `202607190001_reactivate_removed_sync_device.sql`
4. `202611260001_pairing_expiration_error.sql`

El historial SQL/PostgreSQL local de estas migraciones ya fue validado; no se
repitieron esas suites. Los contratos cotejados con Dart son:

- `register_sync_device(p_device_uuid uuid, p_device_name text, p_platform text)`
- `create_pairing_session(p_device_uuid uuid)`
- `claim_pairing_session(p_device_uuid uuid, p_device_name text, p_platform text, p_token text, p_pairing_code text)`
- `list_paired_devices(p_device_uuid uuid)`
- `rename_paired_device(p_current_device_uuid uuid, p_target_device_uuid uuid, p_device_name text)`
- `remove_paired_device(p_current_device_uuid uuid, p_target_device_uuid uuid)`
- Datos sincronizados: REST `markers`, `measurements` y `favorites`, usando
  `uuid, device_uuid, created_at, updated_at, deleted_at, sync_state, payload`.

Pairing es RPC-only para clientes: las tablas de pairing no conceden acceso
directo a `anon`/`authenticated`; las funciones RPC autorizadas se conceden a
`authenticated`. Las tablas de entidades usan RLS por grupo. `settings` existe
en el esquema pero actualmente no forma parte del adaptador REST.

### Aplicar migraciones

Una vez creado y comprobado el nuevo project ref:

Autenticar la CLI de Supabase localmente (sin compartir el token ni la
contraseña DB) y ejecutar el wrapper:

```powershell
powershell -ExecutionPolicy Bypass -File tool/deploy_hosted_qa_migrations.ps1
```

El wrapper pasa `--remote=<ref QA>` sin enlazar el repo al proyecto actual y
solo muestra el preview. Revisar que liste las cuatro migraciones esperadas;
para aplicarlas al mismo ref aislado, ejecutar:

```powershell
powershell -ExecutionPolicy Bypass -File tool/deploy_hosted_qa_migrations.ps1 -Apply
```

La aplicación exige escribir el project ref exacto después del preview. El
wrapper no acepta el ref productivo ni la clave secret/anon legacy. Actualmente
Supabase CLI no está instalado en este entorno, así que el push hospedado sigue
pendiente.

Esto modifica el esquema exclusivamente del proyecto enlazado. Nunca ejecutar
`db reset --remote`, `config push` ni apuntar estos comandos al ref productivo.
La habilitación de Anonymous Sign-Ins es un ajuste del Dashboard; el
`config.toml` local no cambia Auth en el proyecto hospedado.

Luego ejecutar `supabase/diagnostics/hosted_sync_readonly_audit.sql` en el SQL
Editor de ese proyecto y verificar tablas, RLS, grants, funciones y trigger
contra el esquema esperado. Las consultas son de catálogo y no ejecutan RPC ni
leen filas de aplicación.

## Construir sin reemplazar APKs anteriores

No se ejecuta hasta que exista el archivo local anterior. El wrapper valida el
ref, URL, clase de key y package ID; nunca imprime el valor de la key. Cada
ejecución usa un directorio nuevo en D: y rechaza sobrescribirlo.

```powershell
powershell -ExecutionPolicy Bypass -File tool/build_hosted_qa_sync.ps1 -DryRun
powershell -ExecutionPolicy Bypass -File tool/build_hosted_qa_sync.ps1
```

El APK esperado tiene package ID `ar.com.suelosar.hostedqasynctest`; la
variante read-only existente mantiene `ar.com.suelosar.hostedqa`. Instalar el
nuevo APK en Xiaomi será aditivo y no requiere desinstalar ninguna aplicación.

## Prueba manual mínima en Xiaomi

Solo después de verificar el ref QA y aplicar el esquema:

1. Instalar el nuevo APK; no tocar `ar.com.suelosar` ni el APK read-only.
2. Abrir `SuelosAR QA Sync` y tocar **Conectar al proyecto QA**.
3. Confirmar que aparece un device UUID y group UUID, y que el motor termina
   una primera sincronización sin operaciones pendientes.
4. Tocar **Crear / verificar marker SYNC-QA** una vez. La pantalla informa el
   UUID persistente, la cola y cuántas filas con ese UUID devuelve el servidor.
   Repetir el toque reutiliza el mismo UUID para evitar duplicados.
5. Forzar cierre y volver a abrir solo el paquete
   `ar.com.suelosar.hostedqasynctest`; conectar y verificar que conserva
   identidad y marker.
6. Para recuperación offline, conectar primero, activar modo avión, crear el
   marker (queda en la cola local), desactivar modo avión y tocar
   **Sincronizar y verificar de nuevo**. Confirmar cola cero y exactamente una
   fila del UUID sintético en el proyecto QA.

La pantalla no elimina datos remotos automáticamente. No realizar esta prueba
si el host/ref mostrado no es el proyecto QA desechable.

## Estado actual

- Proyecto QA nuevo: todavía no creado.
- Migraciones: preparadas; el push hospedado no se ejecutó.
- APK read-only anterior: preservado y no recompilado.
- Nuevo APK write-enabled: no compilado; falta un project ref y publishable
  key del proyecto QA dedicado.
- Xiaomi y aplicación estable: sin cambios.
