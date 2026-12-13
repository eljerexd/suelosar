# Desarrollo y pruebas — SuelosAR 1.8.0+22

## Checkout y dependencias

La rama estable es `main`; el tag de código `v1.8.0` apunta a la promoción
MapLibre revisada en esta guía. Para un clon nuevo:

```powershell
git clone https://github.com/eljerexd/suelosar.git
cd suelosar
git switch main
flutter pub get
```

`pubspec.yaml` declara Dart `^3.13.0`. Usar una instalación Flutter compatible
con esa restricción. Las versiones exactas de paquetes resueltos están en
`pubspec.lock`; no actualizar dependencias como parte de una tarea de
documentación o sin una necesidad concreta.

## Configuración privada local

Para servicios de sincronización y builds Release, copiar la plantilla
`.vscode/supabase.env.example.json` a `.vscode/supabase.env.json` y completar
solo los defines client-safe requeridos por el proyecto. No poner service-role
keys ni credenciales privadas en la app. No imprimir, adjuntar ni versionar el
archivo local.

La sincronización es opcional: sin los defines de Supabase la app conserva el
modo local. La firma Android Release usa `android/key.properties`; su
contraseña, alias y archivo keystore se mantienen fuera de la documentación y
del repositorio.

## Ejecución local

Windows Release oficial (MapLibre Native):

```powershell
.\build_windows.bat
```

Windows con renderer MapLibre para depuración:

```powershell
flutter run -d windows `
  --dart-define=SUelosAR_MAPLIBRE_NATIVE=true `
  --dart-define-from-file=.vscode/supabase.env.json
```

Android `prod` con MapLibre:

```powershell
flutter run -d <android-device-id> --flavor prod `
  --dart-define=SUelosAR_MAPLIBRE_NATIVE=true `
  --dart-define-from-file=.vscode/supabase.env.json
```

El comando requiere un emulador o dispositivo Android ya autorizado para el
desarrollo. No instalar ni borrar datos de un teléfono físico sin autorización
específica del usuario.

## Validación automatizada

Desde la raíz del proyecto:

```powershell
flutter analyze --no-pub
flutter test --no-pub
git diff --check
```

Las pruebas unitarias verifican funciones puras, reglas de geometría,
transformaciones y modelos sin iniciar un mapa nativo. Las pruebas de widget
verifican pantallas y comportamiento Flutter con dependencias simuladas o
inyectadas. Ninguna de esas dos categorías demuestra por sí sola que una vista
nativa MapLibre o Play Feature Delivery funcione correctamente en Android.

Ejemplos de pruebas focalizadas existentes:

```powershell
flutter test --no-pub test/maplibre_feature_selection_test.dart
flutter test --no-pub test/maplibre_reference_basemap_test.dart
flutter test --no-pub test/maplibre_measurement_data_test.dart
flutter test --no-pub test/province_download_map_overlay_test.dart
```

## Integración y comprobación visual Android

Las pruebas `integration_test/` montan la app y ejercitan plataformas/plugins
reales. Ejecutarlas sobre un emulador Android dedicado:

```powershell
flutter test integration_test/maplibre_android_selection_smoke_test.dart -d <android-device-id>
flutter test integration_test/maplibre_gg12_selection_smoke_test.dart -d <android-device-id>
flutter test integration_test/maplibre_annotations_smoke_test.dart -d <android-device-id>
flutter test integration_test/maplibre_measurement_sync_smoke_test.dart -d <android-device-id>
flutter test integration_test/maplibre_reference_visibility_profile_test.dart -d <android-device-id>
flutter test integration_test/pmtiles_delivery_debug_mode_test.dart -d <android-device-id>
flutter test integration_test/santa_fe_pdf_viewer_test.dart -d <android-device-id>
```

Los nombres de prueba describen cobertura; no son constancia de que todos esos
comandos hayan pasado en cada release. Registrar dispositivo/AVD, build,
comando, exit code y logs cuando se realice una validación.

En cambios GIS se debe comprobar, como mínimo, cámara/pan/zoom, carga y
visibilidad de provincias, selección de polígonos y ficha/atributos, etiquetas
administrativas por zoom, marcadores/GPS, mediciones y retorno al mapa desde un
PDF. En cambios de entrega, probar estados no instalado, progreso, éxito,
error/reintento y lectura offline posterior a instalar el módulo. La prueba de
Play Feature Delivery en emulador no se sustituye por una prueba unitaria.

El batch Windows Release habilita MapLibre Native y exige el archivo local de
defines de Supabase. La compilación y el empaquetado no demuestran por sí solos
el renderizado real; la validación visual de MapLibre Release Windows debe
realizarse por separado. Para ejecutar `flutter run` con FlutterMap fallback,
omitir el define `SUelosAR_MAPLIBRE_NATIVE=true`; el fallback sigue disponible.

## Reglas de cambios

- No hacer del renderer ni del mapa una dependencia de red.
- Mantener `main`/`v1.8.0` como referencia de la arquitectura MapLibre; no
  reintroducir FlutterMap como renderer de producción Android.
- Conservar FlutterMap fallback hasta que su retirada sea una decisión
  explícita y haya paridad probada.
- No modificar estilos o datasets geográficos por conveniencia; medir y
  justificar cambios de representación.
- No cambiar el formato PMTiles ni la entrega provincial si no hay bug
  reproducible o solicitud concreta.
- No debilitar, borrar ni saltar pruebas para lograr un pase.
- Preservar cambios preexistentes, archivos no rastreados y evidencia; no hacer
  `reset`, `clean`, commits o push sin una solicitud explícita.
- No presentar métricas del renderer FlutterMap de versiones anteriores como
  comparación de rendimiento de MapLibre 1.8.0.
