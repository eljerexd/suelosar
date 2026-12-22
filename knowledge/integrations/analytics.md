# Analítica y telemetría

**Estado:** VERIFIED (código; no se comprobó la recepción de eventos)
**Última verificación:** 2026-12-21
**Ámbito:** `lib/analytics/`

- El código de aplicación depende de `AnalyticsService`.
- Windows usa `WindowsInstallAnalyticsService` (no inicializa Firebase) y envía aperturas
  seudónimas a un endpoint propio.
- Las demás plataformas soportadas usan `FirebaseAnalyticsService`.
- Catálogo de eventos y garantías de privacidad: `docs/analytics_and_crashlytics.md`.
- Depuración en Android: `tool/firebase_analytics_debug.ps1`.
