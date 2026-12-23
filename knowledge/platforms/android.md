# Android

**Estado:** VERIFIED (configuración; no se compiló)
**Última verificación:** 2026-12-21
**Ámbito:** `android/`, scripts de build

## Flavors (`android/app/build.gradle.kts`)

| Flavor | applicationId | Provincias |
|---|---|---|
| `prod` | `ar.com.suelosar` | Bajo demanda solo en AAB; el APK los incluye |
| `beta` | `ar.com.suelosar.beta` | Código bajo demanda; el APK los incluye |
| `hostedQa` | `ar.com.suelosar.hostedqa` | QA de solo lectura de Supabase |
| `hostedQaSync` | `ar.com.suelosar.hostedqasynctest` | QA de sincronización |
| `web` | `ar.com.suelosar` | APK standalone; todo como asset. **No es Flutter Web.** |

Módulos dinámicos: `santaFePmtiles`, `buenosAiresPmtiles`, `cordobaPmtiles`
(`com.google.android.play:feature-delivery`). San Luis no tiene módulo. Detalle en
[gis/pmtiles.md](../gis/pmtiles.md).

## APK, AAB y módulos bajo demanda

- **APK `prodRelease`:** lleva los PMTiles de Buenos Aires, Santa Fe y Córdoba dentro (verificado
  en el APK local del 15/12).
- **AAB de Google Play:** según la configuración, esos tres van en módulos bajo demanda. No se
  inspeccionó un AAB.
- **Código de la app:** trata todo Android salvo `web` como bajo demanda, sea APK o AAB.
- **Estado de la descarga (2026-12-22):** Play puede dejar de enviar avisos si se cierra su proceso
  (visto con San Luis: el módulo se instaló y el cartel quedó esperando). Por eso
  `PmtilesDeliveryBridge` además consulta cada segundo `getSessionState` y los módulos instalados.
  **PENDING:** probarlo desde una instalación de Play.

Tabla completa en [gis/pmtiles.md](../gis/pmtiles.md).

## Builds existentes

| Entrada | Resultado |
|---|---|
| `build_android.bat` | APK `prodRelease` con MapLibre. |
| `build_googleplay.bat` | AAB `prodRelease` con MapLibre. |
| `scripts/build_android_release.ps1 -Flavor prod\|beta` | APK verificado (fecha, tamaño, SHA-256). `prod` y `beta` salen con MapLibre. Borra cachés de build seleccionadas. |

Todos usan `--dart-define-from-file=.vscode/supabase.env.json`. La firma Release lee
`android/key.properties` (local; no imprimir).

**No compilar sin pedido explícito** y leer antes la regla de numeración en
[procedures/before_changes.md](../procedures/before_changes.md).

**Protección:** Gradle detiene `prod`, `beta` y `web` sin el define; en Release también rechaza `false` (DEC-013).

## Referencias

- `docs/ANDROID_RELEASE_MAP_DATA_1_8_ES.md` (escrito para 1.8.0+22; la mecánica sigue, la versión no).
- `docs/SUPABASE_HOSTED_QA_XIAOMI.md`, `docs/SUPABASE_HOSTED_QA_SYNC_XIAOMI.md`.

## Pendiente

Estado de publicación en Google Play; prueba de entrega on-demand en esta versión.
