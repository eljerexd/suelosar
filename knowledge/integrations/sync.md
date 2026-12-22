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

## Documentos

- `docs/SUPABASE_SYNC_E2E_AND_PAIRING_DIAGNOSTICS.md`, `docs/SUPABASE_LOCAL_PAIRING_SQL_QA_20261126.md`
- `docs/SUPABASE_HOSTED_QA_XIAOMI.md`, `docs/SUPABASE_HOSTED_QA_SYNC_XIAOMI.md`
- Históricos por fase: `docs/synchronization_phase3.md`, `phase5.md`, `phase6.md`

No ejecutar pruebas con escrituras contra el proyecto de producción.
