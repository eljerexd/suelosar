# SuelosAR

Aplicación Flutter (Android y Windows) para consultar las Cartas de Suelo del INTA
en Argentina. Funciona **offline**: mapas, series de suelo y PDFs viajan con la
aplicación o con sus módulos on-demand.

Versión de trabajo: `1.8.1+33` (ver `pubspec.yaml`). La arquitectura completa está
en [PROJECT.md](PROJECT.md) y en `docs/`.

## Qué incluye

- Mapa de polígonos de suelo por provincia: Buenos Aires, Santa Fe y Córdoba.
- Mapa base de referencia (provincias, departamentos, ríos, rutas, ciudades).
- Búsqueda de series, favoritos, marcadores personales y mediciones.
- Cartas de suelo en PDF por provincia.
- Sincronización de datos entre dispositivos vía Supabase, con vinculación por código.
- Actualizador de Windows desde GitHub Releases (incluye paquetes diferenciales).

## Estructura

```
lib/
  main.dart                    arranque: identidad, sync, actualizador, runApp
  app/app_routes.dart          rutas: /, /gis-map, /favorites, /soil-maps,
                               /personal-markers, /measurements, /settings, /synchronization
  gis/                         motor GIS (ver PROJECT.md, sección GIS)
    engine/                    SoilMapEngine, MapLibreEngine, FlutterMapEngine,
                               GisRendererSelector
  sync/ pairing/               sincronización Supabase y vinculación de dispositivos
  services/                    actualizador Windows, instalación, pairing, sync
  analytics/                   analítica de instalación de Windows
  screens/ widgets/            UI
assets/
  maps/                        PMTiles de polígonos y mapas base JSON por provincia
  data/                        índices de series y metadatos
  pdfs*/                       cartas de suelo PDF (general, Santa Fe, Córdoba)
android/                       flavors y módulos Play Feature Delivery por provincia
supabase/                      config, migraciones y auditoría SQL de solo lectura
tool/                          generadores y scripts de build/QA (ver abajo)
test/, integration_test/       tests unitarios, de widgets e integración
docs/                          documentación técnica y reportes de QA
```

## Requisitos locales (no versionados)

- `.vscode/supabase.env.json`: configuración de Supabase para compilar. Obligatorio
  en todo build (ver abajo). No se commitea.
- `android/key.properties` y el keystore (`.jks`) para firmar releases. Ver
  [README-SECURITY.md](README-SECURITY.md) y las plantillas `key.properties.example`
  y `secrets.properties.example`.
- `tool/prerequisites/vc_redist.x64.exe`: redistribuible de Visual C++ que
  requiere el instalador de Windows. Es un binario de terceros; se obtiene aparte
  y no se versiona.

## Comandos

```powershell
flutter pub get
flutter analyze
flutter test
flutter run --dart-define-from-file=.vscode/supabase.env.json
```

Build Windows (Release):

```powershell
.\build_windows.bat
```

Build Android (APK standalone con MapLibre, flavor `web`):

```powershell
flutter build apk --release --flavor web `
  --dart-define=SUelosAR_MAPLIBRE_NATIVE=true `
  --dart-define-from-file=.vscode/supabase.env.json
```

No modificar `versionName` ni `versionCode` sin autorización explícita. Los builds
de desarrollo y pruebas no incrementan la versión; para un build de release se
propone la numeración y se espera la autorización. No publicar ni distribuir sin
autorización. Los artefactos generados (APK, AAB, instaladores, símbolos) se
guardan fuera del repositorio.

## Flavors Android

`prod`, `beta`, `hostedQa`, `hostedQaSync` y `web` (dimensión `env`). Los módulos
Play Feature Delivery `buenosAiresPmtiles`, `santaFePmtiles` y `cordobaPmtiles`
entregan los PMTiles de cada provincia bajo demanda.

## Estado de validación

Procedimientos de prueba y QA: `docs/DESARROLLO_Y_PRUEBAS_1_8_ES.md`. Un cambio
no se considera terminado sin `flutter analyze` y `flutter test` en verde.

## Documentación

- [PROJECT.md](PROJECT.md): visión, arquitectura y reglas de desarrollo.
- [README-SECURITY.md](README-SECURITY.md): manejo de claves y credenciales.
- `docs/ARQUITECTURA_GIS_MAPLIBRE_1_8_ES.md`: motor GIS y selección de renderer.
- `docs/DESARROLLO_Y_PRUEBAS_1_8_ES.md`: desarrollo, pruebas y builds.
- `docs/ANDROID_RELEASE_MAP_DATA_1_8_ES.md`: datos de mapa y módulos Android.
- `docs/SUPABASE_SYNC_E2E_AND_PAIRING_DIAGNOSTICS.md`: sincronización y vinculación.
