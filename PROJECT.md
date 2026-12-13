# SuelosAR

## Visión del proyecto

SuelosAR es una aplicación SIG (Sistema de Información Geográfica) profesional para consultar las Cartas de Suelo del INTA de Argentina.

El objetivo es ofrecer una herramienta completamente offline, rápida y confiable para ingenieros agrónomos, estudiantes, técnicos e investigadores.

La aplicación debe priorizar:

* funcionamiento offline;
* rendimiento;
* precisión geográfica;
* arquitectura simple y mantenible;
* experiencia de usuario profesional.

---

# Estado actual

Actualmente el proyecto ya dispone de:

* Visualización de polígonos de suelo desde PMTiles para Buenos Aires, Santa Fe y Córdoba.
* Dos motores de render detrás de `SoilMapEngine`: MapLibre nativo y FlutterMap.
  En Windows se usa MapLibre si Vulkan inicializa correctamente; si no, FlutterMap.
  La selección es interna; no hay selector visible para el usuario.
* Mapa base de referencia offline por provincia (provincias, departamentos, ríos,
  rutas, ciudades) desde `assets/maps/agronomic_reference_map*.json`.
* Búsqueda de series, cartas de suelo en PDF, selección de polígonos, marcadores,
  favoritos y mediciones.
* Sincronización entre dispositivos con Supabase (autenticación anónima, vinculación
  por código, cola persistente).
* Actualizador de Windows desde GitHub Releases, con paquetes diferenciales
  verificados por SHA-256 y instalador completo como recuperación.

---

# Objetivos futuros

Prioridad alta:

* GPS offline.
* Mapa base de referencia offline.
* Buscador de series de suelo.
* Memorias descriptivas.
* Escala gráfica y herramientas cartográficas.

Prioridad media:

* Índice de productividad.
* Capacidad de uso.
* Favoritos.
* Marcadores.
* Medición de distancias.

Prioridad baja:

* IA para consultas sobre series de suelo.
* Estadísticas.
* Exportación.

---

# Tecnologías

* Flutter / Dart
* MapLibre nativo (`maplibre`, `maplibre_native`) y `flutter_map`
* PMTiles y Mapbox Vector Tiles (MVT)
* Supabase (autenticación anónima, RPC, migraciones SQL)
* Play Feature Delivery (Android) y Inno Setup (Windows)
* Git

---

# Arquitectura

La aplicación está dividida en módulos.

lib/

* main.dart: arranque (identidad de dispositivo, migración local, sync, actualizador, `runApp`).
* app/: rutas de la aplicación.
* analytics/: analítica de instalación de Windows.
* constants/, models/, repositories/, export/, utils/
* gis/: motor GIS, capas, repositorios PMTiles y engines (`gis/engine/`).
* pairing/ y sync/: sincronización, vinculación de dispositivos y gates de arranque.
* screens/ y widgets/: UI (una pantalla por archivo).
* services/: actualizador de Windows, manifiesto de instalación, pairing y sync.

Los entrypoints de QA (`sync_qa_main.dart`, `sync_hosted_qa_main.dart`,
`sync_hosted_qa_sync_main.dart`) son alternativos al principal y no cambian la app.

El módulo GIS es independiente del resto de la aplicación en su API: la UI usa
`SoilMapEngine`, no un widget de mapa concreto.

Documentación técnica detallada: `docs/ARQUITECTURA_GIS_MAPLIBRE_1_8_ES.md`,
`docs/SUPABASE_SYNC_E2E_AND_PAIRING_DIAGNOSTICS.md`, `docs/WINDOWS_DIFFERENTIAL_UPDATER_*`.

---

# Reglas de desarrollo

## No modificar el motor GIS

El motor GIS (PMTiles, renderer, cachés, decodificación, hit testing y optimizaciones) se considera estable.

No debe modificarse para agregar nuevas funcionalidades salvo que exista un error demostrado o una mejora importante de rendimiento.

---

## Cambios pequeños

Cada nueva funcionalidad debe implementarse mediante cambios pequeños y aislados.

Evitar refactorizaciones grandes.

---

## Offline First

Toda funcionalidad debe funcionar completamente offline.

No depender de servicios web para el funcionamiento normal.

---

## Rendimiento

Mantener el rendimiento del mapa como prioridad.

No introducir cambios que aumenten innecesariamente:

* tiempo de render;
* uso de memoria;
* reconstrucciones del mapa;
* decodificaciones repetidas.

---

## Arquitectura

No colocar lógica de negocio en main.dart.

Una pantalla por archivo.

Widgets reutilizables.

Servicios independientes.

Código limpio y documentado.

---

## Validación

Toda modificación debe finalizar con:

* flutter analyze
* flutter test

Cuando corresponda, verificar también la aplicación Windows o Android de forma manual.

---

## Regresiones

Si una nueva funcionalidad rompe una existente:

* restaurar primero el comportamiento anterior;
* luego reimplementar la funcionalidad con cambios mínimos.

Nunca solucionar una regresión mediante una refactorización completa si existe una alternativa más pequeña.

---

# Filosofía del proyecto

La prioridad no es agregar muchas funciones.

La prioridad es construir una herramienta estable, rápida y profesional que un ingeniero agrónomo pueda utilizar durante muchos años incluso sin conexión a Internet.

# Cómo implementar nuevas funcionalidades

Toda nueva funcionalidad debe seguir este orden:

1. Comprender la arquitectura existente.
2. Modificar únicamente los archivos necesarios.
3. Evitar refactorizaciones innecesarias.
4. Mantener compatibilidad con el motor GIS.
5. Verificar que no existan regresiones.
6. Ejecutar:
   - flutter analyze
   - flutter test
7. Probar manualmente la aplicación cuando el cambio afecte la interfaz o el mapa.

El objetivo es mantener una evolución incremental del proyecto, evitando cambios masivos que puedan romper funcionalidades existentes