# Sincronización (Supabase)

**Estado:** VERIFIED (código y migraciones; no se contactó ningún servicio)
**Última verificación:** 2026-12-21
**Ámbito:** `lib/sync/`, `lib/pairing/`, `supabase/`

**Sistema protegido:** no modificar autenticación, sesiones, UUID, RPC, esquema ni servicios
sin autorización explícita.

- Opcional: sin `SUPABASE_URL` y `SUPABASE_PUBLISHABLE_KEY` en el build la app queda en modo local.
- Autenticación anónima; vinculación de dispositivos por código o token.
- Se sincronizan **marcadores, mediciones y favoritos de unidad**
  (`lib/sync/supabase_sync_backend_adapter.dart`, mapa `_tables`).
  Existe la tabla `settings` en la primera migración, pero el adaptador no la usa.
- Los favoritos de cartas PDF no se sincronizan.
- Persistencia local con `shared_preferences`; cola persistente y cursor incremental.
- Conflictos: gana la versión más reciente.
- Migraciones: cinco archivos en `supabase/migrations/`. **PENDING:** cuáles están aplicadas en
  cada proyecto hospedado (`supabase/diagnostics/README.md` explica la auditoría de solo lectura).

## Sesión perdida y nueva vinculación (2026-12-22)

Si Supabase rechaza el token de renovación, la sesión se borra del equipo y el guard de
continuidad impide crear otra cuenta solo (`previousSessionMissing`). Antes no había salida.

Ahora (`SyncBootstrap.needsRelink`) el círculo de Inicio muestra una alerta y **Agregar
dispositivo** pide confirmación antes de empezar de nuevo (`lib/sync/sync_identity_reset.dart`):
UUID de dispositivo nuevo (el servidor liga el anterior a la cuenta vieja), y se borran usuario
ligado, grupo, cursor, última sincronización, último error e historial inicial completado. Los
marcadores, mediciones, favoritos y la cola quedan. Solo ocurre por acción del usuario.

**Límites:** los registros ya marcados como sincronizados no se vuelven a subir; si el equipo se
vincula a un grupo distinto del anterior, no pasan a ese grupo (re-subirlos con el mismo UUID
chocaría con las políticas RLS del grupo viejo). El equipo anterior queda en la lista de los
demás hasta quitarlo. **PENDING:** probarlo contra un proyecto hospedado y en un teléfono.

## Errores de renovación sin red (2026-12-24)

Un fallo reintentable (sin Internet o sin DNS) llega como error del stream de sesión. Los escuchas
deben usar `listenToAuthState` (`lib/sync/auth_state_subscription.dart`): sin manejo de error,
Crashlytics lo registra como fatal. La sesión se conserva; queda anotado en el diagnóstico.

## Documentos

- `docs/SUPABASE_SYNC_E2E_AND_PAIRING_DIAGNOSTICS.md`, `docs/SUPABASE_LOCAL_PAIRING_SQL_QA_20261126.md`
- `docs/SUPABASE_HOSTED_QA_XIAOMI.md`, `docs/SUPABASE_HOSTED_QA_SYNC_XIAOMI.md`
- Históricos por fase: `docs/synchronization_phase3.md`, `phase5.md`, `phase6.md`

No ejecutar pruebas con escrituras contra el proyecto de producción.
