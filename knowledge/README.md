# Base de conocimiento de SuelosAR

Capa de organización y consulta sobre la documentación que ya existe. No la reemplaza ni la
copia: la mayoría de los documentos sigue en `docs/`, en la raíz o junto a su módulo.
La integración soportada es Claude Code.

## Cómo navegarla

1. Empezá por [INDEX.md](INDEX.md) y elegí el área afectada.
2. Abrí solo los documentos de esa área. No hace falta leer todo.
3. Comprobá contra el código antes de actuar: el código muestra qué existe; la
   documentación explica intención, contexto y procedimiento.
4. Revisá [decisiones](decisions/DECISIONS.md) y [problemas conocidos](known_issues/KNOWN_ISSUES.md).

## Buscar y validar

Desde la raíz del repositorio, en Windows:

```powershell
.\knowledge\tools\knowledge.cmd search PMTiles Android
.\knowledge\tools\knowledge.cmd search "Santa Fe" series -Category gis
.\knowledge\tools\knowledge.cmd search rollback -Tag windows
.\knowledge\tools\knowledge.cmd index
.\knowledge\tools\knowledge.cmd status
.\knowledge\tools\knowledge.cmd validate
```

| Comando | Qué hace |
|---|---|
| `search <términos>` | Documentos del catálogo que contienen **todos** los términos (sin distinguir mayúsculas ni acentos). Una frase entre comillas se busca literal. |
| `index` | Lista el catálogo agrupado por categoría. |
| `status` | Cuenta documentos por estado y categoría. |
| `validate` | Comprueba catálogo, estados, fechas, fuentes, rutas y enlaces. Sale con código 1 si hay errores; las advertencias no cambian el código. |

Todos los comandos son de solo lectura. Requieren Windows PowerShell 5.1 o superior; no hay
dependencias. `knowledge.cmd` ejecuta `knowledge.ps1` con la política de ejecución relajada
solo para ese proceso.

**Limitaciones de la búsqueda:** es textual. No entiende sinónimos ni significado, no busca en
el código y no indexa documentos ausentes del catálogo. Para el código usá la búsqueda del
editor o `git grep`.

Las pruebas del validador están en `knowledge/tools/test-knowledge.ps1`.

## Catálogo

`catalog.yaml` usa un subconjunto de YAML que el script sabe leer: una lista `documents` con
claves simples y listas en una línea (`[a, b]`). No usar anclas, bloques multilínea ni listas
con guiones dentro de una entrada.

| Campo | Regla |
|---|---|
| `id` | Único y estable. |
| `path` | Relativa a la raíz, con `/`. Nunca absoluta. |
| `title`, `category`, `summary` | Obligatorios. |
| `status` | Ver [KNOWLEDGE_RULES.md](KNOWLEDGE_RULES.md). |
| `last_verified` | Solo si se comprobó realmente; obligatorio en `VERIFIED`. |
| `sources` | Evidencia; obligatorio en `VERIFIED`. |
| `tags`, `related_paths` | Opcionales. |
| `local_only` | `true` para archivos ignorados por Git que pueden faltar en otro clon. |

## Mantenimiento

**Obligatorio** al cerrar cada tarea importante, sin esperar un recordatorio
([DEC-014](decisions/DECISIONS.md)). Es importante si cambió funcionalidades, arquitectura,
módulos, configuración, plataformas o decisiones técnicas. Un cambio trivial sin impacto
documental no se registra.

1. Evaluar si la tarea es importante e identificar los documentos afectados.
2. Comparar lo documentado con la implementación real.
3. Actualizar solo esos documentos, distinguiendo **implementado** (está en el código),
   **probado** (qué prueba pasó), **validado** (comprobado en ejecución o dispositivo real) y
   **pendiente**.
4. Añadir o corregir fuentes y `last_verified` (solo si se volvió a comprobar).
5. Actualizar `catalog.yaml` e `INDEX.md` cuando corresponda.
6. Registrar en `decisions/DECISIONS.md` solo decisiones efectivamente aprobadas; las propuestas
   quedan como `PROPOSED`.
7. No reescribir documentación histórica en silencio ni borrar archivos: anotar qué quedó
   reemplazado y por qué.
8. Ejecutar `validate`.
9. Informar qué documentos se actualizaron y qué no se pudo verificar.

Editar estos documentos dentro del alcance de la tarea no requiere permiso por archivo. No
autoriza cambiar código fuera de la tarea, versiones, builds, instalaciones, publicaciones,
commits ni push. Si la tarea es de solo lectura, no editar: informar lo que habría que actualizar.
**Documento nuevo:** crearlo, sumarlo a `catalog.yaml`, enlazarlo desde `INDEX.md` y validar.
**Decisión nueva:** siguiente ID `DEC-NNN`, con contexto, estado, decisión, consecuencias y fuentes.
