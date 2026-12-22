# Problemas conocidos y riesgos

**Estado:** PENDING (registro de lo abierto; no se reprodujo ninguno en esta revisión)
**Última verificación:** 2026-12-21

| ID | Problema | Estado conocido | Fuente |
|---|---|---|---|
| KI-01 | Etiquetas de localidades no se dibujaban en MapLibre | Registrado como no resuelto, con tres hipótesis descartadas. Hay notas posteriores de una "corrección de localidades" (1.8.1+24). **Sin validación actual confirmada:** no dar por resuelto ni por vigente sin mirar la app. | `AGENTS.md`, `integration_test/maplibre_locality_zoom_recovery_test.dart` |
| KI-02 | Actualización diferencial de Windows sin aceptación de punta a punta; rollback no validado | Abierto | [platforms/windows.md](../platforms/windows.md) |
| KI-03 | GIS que no cargó tras actualizar en Hyper-V (sin Vulkan utilizable) | Corrección implementada; QA visual pendiente | `docs/WINDOWS_GIS_RENDERER_COMPATIBILITY_FIX_ES.md` |
| KI-04 | Paridad MapLibre/FlutterMap no demostrada | Abierto | `AGENTS.md` |
| KI-05 | PMTiles de Buenos Aires solo local (ignorado por Git), mientras sus metadatos sí están commiteados | Riesgo de pérdida o desajuste | `.gitignore`, [gis/pmtiles.md](../gis/pmtiles.md) |
| KI-06 | Atribución y autorización de documentos de San Luis no formalizada | Abierto | `lib/gis/san_luis_province_config.dart` |
| KI-09 | Integración de series de San Luis en curso: sin commitear, PDF presente pero en `review`, sin validación en ejecución | Abierto al 21/12 | [ficha](../gis/provinces/san_luis.md) |
| KI-07 | Descripciones genéricas de plantilla en `pubspec.yaml` y `web/index.html` | Cosmético | esos archivos |
| KI-08 | `log.txt` (~900 KB, salida de herramientas) está versionado | Higiene del repositorio; no se tocó | `log.txt` |
| KI-10 | PMTiles de Buenos Aires, Santa Fe y Córdoba duplicados en la carpeta Release de Windows | Anomalía pendiente de investigación; instalador no inspeccionado | [gis/pmtiles.md](../gis/pmtiles.md) |
| KI-11 | APK Release locales del 15/12 sin MapLibre | **Causa identificada** (comando sin flavor ni define). Los APK siguen en `build/`; no usarlos como paquetes de producción | Detalle abajo |

## KI-11: APK del 15/12 sin MapLibre

> Antecedente sobre artefactos antiguos. **No describe la producción**, que usa MapLibre (DEC-012).

**Comando que los produjo** (sesión de Claude Code del 15/12, registro local de la sesión):

```text
flutter build apk --release --dart-define-from-file=.vscode/supabase.env.json
```

Sin `--flavor` y sin `--dart-define=SUelosAR_MAPLIBRE_NATIVE=true`.

| Evidencia | Qué muestra |
|---|---|
| Registro de la sesión | Comando lanzado después de un build de Windows (también sin el define) que terminó a las 20:48; el de APK finalizó a las 21:11 |
| Salida guardada del comando | `assembleRelease` (1352 s), `Gradle build failed to produce an .apk file`, código 1 |
| `build/app/outputs/flutter-apk/` | Los cinco APK Release (`beta`, `hostedQa`, `hostedQaSync`, `prod`, `web`) escritos entre 21:05 y 21:11 |
| `output-metadata.json` | Release: `versionCode` 35 en los cinco; `versionName` `1.8.1` o con sufijo del flavor |
| `.dart_tool/flutter_build/` (compilaciones del 15/12) | Ninguna contiene el código de `MapLibreMap` |

**Conclusión:** sin `--flavor`, Gradle compiló todos los flavors. El error final es de la
herramienta al no hallar un APK sin flavor, pero los APK por flavor ya estaban escritos. La causa
fue **usar un comando distinto de los scripts oficiales**; no hay indicios de caché reutilizada.
`build_android.bat` habría pasado `--flavor prod` y el define.

**No demostrado:** si alguno de estos APK se instaló, compartió o publicó. No se asume que sean
los de Google Play. No se revisó el interior de los APK `hostedQa` y `hostedQaSync`.

**Mitigado (DEC-013):** Gradle y CMake rechazan builds sin el define, y en Release también `false`.

**Riesgo que sigue abierto:** los APK del 15/12 siguen en `build/`; no distribuirlos.
El historial de PowerShell del equipo (sin fechas) contiene `flutter build apk` y
`flutter build appbundle --release` sin el define. Usar siempre los scripts de producción.
