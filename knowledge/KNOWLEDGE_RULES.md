# Reglas de conocimiento

## Estados

| Estado | Cuándo usarlo | Evidencia exigida |
|---|---|---|
| `VERIFIED` | Lo afirmado se comprobó contra código, configuración, test o fuente primaria. | `sources` y `last_verified` en el catálogo. |
| `UNVERIFIED` | No se comprobó directamente. | Ninguna. |
| `HISTORICAL` | Describe un estado o una ejecución anterior (informes de QA, auditorías fechadas). | Fecha o contexto del propio documento. |
| `PENDING` | Falta investigar o confirmar. | Indicar qué falta. |
| `CONFLICT` | Dos o más fuentes son incompatibles, o el documento contradice el código. | Fila en [audit/OPEN_QUESTIONS.md](audit/OPEN_QUESTIONS.md). |
| `PROPOSED` | Propuesta no aprobada o no implementada. | Origen de la propuesta. |

`VERIFIED` se refiere a la fecha indicada y al árbol de trabajo de ese día, no garantiza
vigencia posterior. Dentro de un documento `VERIFIED` pueden quedar puntos marcados como
`PENDING`. Comprobar por lectura de código no equivale a probar en ejecución.

## Trazabilidad

- Toda afirmación específica nombra el archivo donde se puede comprobar.
- No usar números de línea como única referencia: cambian.
- `last_verified` es la fecha real de la comprobación.
- La antigüedad por sí sola no vuelve falso un documento.
- No presentar una idea o recomendación como función existente ni como decisión adoptada.

## Contradicciones

1. No editar de inmediato el documento original.
2. Compararlo con el código y la configuración actuales.
3. Registrar ambas versiones en `audit/OPEN_QUESTIONS.md`.
4. Para el estado actual de la implementación manda la evidencia del código.
5. Para **reglas de trabajo** incompatibles (por ejemplo, numeración de builds) el código no
   decide: preguntar al usuario y mientras tanto aplicar la opción más conservadora.
6. No borrar la historia.

## Preservación

No mover ni borrar documentación existente para ordenarla: indexarla donde está. No copiar
secretos, valores de configuración local ni contenidos de `.vscode/supabase.env.json` a la base.
