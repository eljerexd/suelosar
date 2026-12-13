# Android, distribución y datos provinciales — SuelosAR 1.8.0+22

## Identidad verificada

- Versión de `pubspec.yaml`: `1.8.0+22` (`versionName` 1.8.0, `versionCode` 22).
- Aplicación Android de producción: `ar.com.suelosar`.
- Rama estable inspeccionada: `main`.
- Tag local `v1.8.0`: apunta al commit actual de promoción `ec42ff9`.
- El tag confirma una versión en Git; este documento no afirma que haya sido
  subida o publicada en Google Play.

## Flavors Android

| Flavor | ID de aplicación | Datos provinciales | Renderer al usar el flujo documentado |
| --- | --- | --- | --- |
| `prod` | `ar.com.suelosar` | Módulos Play bajo demanda | MapLibre Native cuando se incluye `SUelosAR_MAPLIBRE_NATIVE=true` |
| `beta` | `ar.com.suelosar.beta` | Módulos Play bajo demanda | El script de APK actual omite el define y, por tanto, usa FlutterMap |
| `web` | `ar.com.suelosar` | PMTiles incluidos como assets regulares; sin entrega bajo demanda | Depende del define; incluirlo para usar MapLibre |

`web` es un flavor Android para el APK standalone distribuido directamente;
no es Flutter Web. `prod` y `web` comparten el application ID base. Evitar
instalarlos como si fueran aplicaciones paralelas.

## Instalación provincial bajo demanda

El AAB `prodRelease` declara tres módulos de recursos sin código de aplicación:

- `buenosAiresPmtiles` — `assets/maps/soil_polygons.pmtiles`.
- `santaFePmtiles` — `assets/maps/santa_fe_soil_polygons.pmtiles`.
- `cordobaPmtiles` — `assets/maps/cordoba_soil_polygons.pmtiles`.

El paquete base no obliga a descargar todas las provincias. La pantalla solicita
el módulo de la cobertura que la persona quiere usar; Play transmite progreso y
estado por el canal nativo `PmtilesDeliveryBridge` y el canal Dart
`PmtilesDeliveryChannel`. El puente comparte un stream de eventos, asocia
actualizaciones a módulo/sesión y serializa la instalación de módulos
distintos. Llamadas simultáneas al mismo módulo comparten la operación en curso.
No describir las instalaciones como paralelas.

Cuando la instalación termina, Android refresca el `AssetManager`, la app
verifica la disponibilidad de los assets y el repositorio lee el PMTiles local.
La descarga inicial requiere Play/conexión; los mapas ya instalados pueden
consultarse offline. En el flavor `web`, los archivos van dentro del APK y no
se solicita la sesión Play.

## Defines y configuración local

La variante `prodRelease` de MapLibre debe compilarse con:

```text
--dart-define=SUelosAR_MAPLIBRE_NATIVE=true
```

Los builds Release también usan
`--dart-define-from-file=.vscode/supabase.env.json`. El archivo es local y
contiene valores de configuración; no imprimirlo, copiar sus valores a logs ni
incluirlo en artefactos.

Gradle toma la configuración de firma Release de `android/key.properties`. Ese
archivo y el keystore son locales y no se documentan aquí con rutas, alias o
contraseñas. Las variantes Android Debug usan la clave Debug local. `beta`
separa el package ID para instalar QA junto a `prod`, pero su build type
Release apunta al mismo `signingConfig` Release; el proyecto no define una
clave Release QA independiente en este gradle.

## Builds oficiales del proyecto

Ejecutar desde la raíz del repo. Para un APK de producción, se recomienda el
script PowerShell: acepta `prod` o `beta`, comprueba el archivo de configuración,
añade MapLibre solo para `prod`, invalida directorios de build seleccionados y
verifica timestamp, tamaño, SHA-256 y símbolos del APK creado.

```powershell
powershell -ExecutionPolicy Bypass -File scripts/build_android_release.ps1 -Flavor prod
powershell -ExecutionPolicy Bypass -File scripts/build_android_release.ps1 -Flavor beta
```

Los batches de producción preservan la ruta simple ya usada por el proyecto:

```powershell
.\build_android.bat
.\build_googleplay.bat
```

`build_android.bat` genera el APK `prodRelease`. `build_googleplay.bat` genera
el AAB `prodRelease` e incluye MapLibre y el archivo de defines. El batch llama
a Flutter, pero no realiza la validación de identidad/hash que sí hace el
script PowerShell para APKs.

El flavor `web` no está incluido en `scripts/build_android_release.ps1`. Su
comando manual derivado de `android/app/build.gradle.kts`, si se necesita un APK
standalone con MapLibre, es:

```powershell
flutter build apk --release --flavor web `
  --dart-define=SUelosAR_MAPLIBRE_NATIVE=true `
  --dart-define-from-file=.vscode/supabase.env.json
```

No se ejecutó ese build como parte de la actualización documental.

## Verificación del AAB

Salida esperada del batch de Google Play:
`build/app/outputs/bundle/prodRelease/app-prod-release.aab`.
Después del build, registrar fecha, tamaño y SHA-256:

```powershell
Get-Item .\build\app\outputs\bundle\prodRelease\app-prod-release.aab |
  Select-Object FullName,Length,LastWriteTime
Get-FileHash .\build\app\outputs\bundle\prodRelease\app-prod-release.aab -Algorithm SHA256
```

Si `bundletool` está instalado, validar el bundle y revisar identidad/versión:

```powershell
bundletool validate --bundle="build/app/outputs/bundle/prodRelease/app-prod-release.aab"
bundletool dump manifest --bundle="build/app/outputs/bundle/prodRelease/app-prod-release.aab" --xpath="/manifest/@package"
bundletool dump manifest --bundle="build/app/outputs/bundle/prodRelease/app-prod-release.aab" --xpath="/manifest/@android:versionCode"
```

Para generar APKs de prueba de instalación de módulos, usar un emulador dedicado
y las instrucciones `--local-testing` de la
[documentación oficial de bundletool](https://developer.android.com/tools/bundletool).
Esa prueba instala una app y no forma parte de la validación documental. No
usar una APK de prueba firmada con Debug para actualizar la instalación de
producción.

En esta máquina `bundletool` no está en `PATH`; los comandos anteriores no se
ejecutaron. No se instaló ninguna herramienta para esta tarea.

## Windows

`build_windows.bat` conserva el build Release, exige el mismo archivo local de
defines de Supabase y pasa `SUelosAR_MAPLIBRE_NATIVE=true`. La compilación
Windows Release/runtime se valida por separado; este documento no afirma que
el tag `v1.8.0` haya sido publicado en un canal Windows.

## Referencias de implementación

- `android/app/build.gradle.kts`, `android/settings.gradle.kts`.
- `android/buenosAiresPmtiles/`, `android/santaFePmtiles/`,
  `android/cordobaPmtiles/`.
- `lib/gis/pmtiles_delivery.dart`, `lib/gis/pmtiles_delivery_channel.dart`.
- `lib/gis/buenos_aires_pmtiles_delivery.dart`,
  `lib/gis/santa_fe_pmtiles_delivery.dart`,
  `lib/gis/cordoba_pmtiles_delivery.dart`.
- `android/app/src/main/kotlin/ar/com/suelosar/PmtilesDeliveryBridge.kt`.
- `build_android.bat`, `build_googleplay.bat`,
  `scripts/build_android_release.ps1`, `build_windows.bat`.
