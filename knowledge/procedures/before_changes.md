# Antes de modificar, compilar o publicar

**Estado:** VERIFIED (reglas escritas; numeración decidida el 21/12/2026, DEC-009)
**Última verificación:** 2026-12-21
**Ámbito:** reglas de trabajo de `AGENTS.md`, `CLAUDE.md` y `PROJECT.md`

Este documento resume; ante la duda, leer los originales.

## Antes de tocar el mapa (`lib/gis/`)

1. Explicar qué se cambia, por qué y cómo afecta a cada motor ([arquitectura](../architecture/gis_architecture.md), `CLAUDE.md`).
2. No modificar `gis_repository.dart`, caché, carga PMTiles, MVT ni el pipeline sin bug demostrado.
3. No reemplazar FlutterMap de golpe ni quitar dependencias GIS; no agregar dependencias sin pedido.
4. No cambiar la selección de motores sin autorización.
5. El mapa actual debe seguir funcionando; cambios pequeños y reversibles.
6. Leer [gis/overview.md](../gis/overview.md), [gis/data_models.md](../gis/data_models.md),
   [decisiones](../decisions/DECISIONS.md) y [problemas](../known_issues/KNOWN_ISSUES.md).
7. No mezclar modelos provinciales.

## Validación

- `flutter analyze` y `flutter test` al terminar.
- Ejecutar la aplicación cuando el cambio afecte render, GPS, animaciones, selección, PMTiles o
  plataforma. Un test no demuestra que la vista nativa funcione.

## Autorizaciones

**Origen: instrucciones del usuario** ([DEC-010](../decisions/DECISIONS.md), 21/12/2026). No son
criterio de esta base. Requieren autorización explícita, cada una por separado:

| Acción | Regla |
|---|---|
| Commit | No crear commits sin autorización. |
| Push | No hacer push sin autorización; autorizar un commit no lo incluye. |
| Build | Binarios de distribución solo con autorización; la numeración se decide aparte (DEC-009). |
| Instalación | No instalar en dispositivos ni instalar o quitar dependencias sin autorización. |
| Publicación | Nunca publicar ni distribuir (releases, Play, subidas) sin autorización. |

Además, escribir en servicios hospedados requiere pedido explícito (reglas del encargo de la base).

## Compilar

- **Siempre** `--dart-define-from-file=.vscode/supabase.env.json`. Si falta, detenerse. No mostrar su contenido.
- Para MapLibre, agregar `--dart-define=SUelosAR_MAPLIBRE_NATIVE=true`.
- Para producción usar `build_android.bat`, `build_googleplay.bat` o `build_windows.bat`.
  Android y Windows rechazan un build sin el define; Release exige `true` (DEC-013)
  ([KI-11](../known_issues/KNOWN_ISSUES.md)).
- **Numeración (regla definitiva, [DEC-009](../decisions/DECISIONS.md)):**
  - No modificar `versionName` ni `versionCode` sin autorización explícita.
  - Los builds de desarrollo y pruebas no incrementan versiones.
  - Ante un pedido de build de release: proponer la numeración y esperar la autorización.
  - Nunca publicar ni distribuir sin autorización.
- Windows: build ≤ 65535.

## Preparar una release

1. Confirmar rama, HEAD y árbol: no todo el árbol local pertenece a una release.
2. Confirmar versión y canal con el usuario.
3. Tag, instalador y `.sha256` con la misma versión completa.
4. Mantener el Setup completo como recuperación; ver [platforms/windows.md](../platforms/windows.md).
5. No publicar lo que no se probó; reportar lo que falta.
