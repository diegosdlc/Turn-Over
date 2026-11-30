# Pruebas generativas (QA-007)

```sh
npm run test:invariants
```

La suite por defecto ejecuta 32 casos sintéticos (8 semillas por misión, hasta 24 acciones) y 12 casos de campaña real (cuatro niveles por tres facciones, hasta 12 acciones), además de controles del oráculo, reducción y comparación de poda. Los casos terminan antes si hay resultado. No hay estimación de win rate ni prueba estadística de fuerza de IA; QA-009/010/012 se ocupan de eso.

- Las posiciones sintéticas combinan piezas base/evolucionadas, obstáculos, reserva, cierres y objetivos. Las campañas usan los presets CSV, presupuesto y tres oleadas reales; se aleatorizan solo elecciones legales de colocación y desempates de despliegue. Los agentes mezclan elección legal pseudoaleatoria y búsquedas por nodos.
- Comprobaciones estructurales independientes: ocupación física (no confundir con desactivación de objetivo), límites, obstáculos, identificadores, referencias, prisioneros, reservas, cuotas/compromisos, contadores y cargas; tras cada acción se comprueba paridad con simulación, turno/skip, inmovilidad y resultado terminal. Se comprueba conectividad por flood fill independiente tras cierre no terminal y reversibilidad de probes. Se ensayan búsquedas con reloj acelerado, timeout y excepción, no mutación, guardado/restauración de combate sintético y comparación de scores podados/no podados. No se pretende demostrar exhaustivamente las 17 invariantes en todos los estados posibles; las pruebas dirigidas anteriores cubren otros casos.
- Fallos producen JSON en `testing-artifacts/` (o `QA_ARTIFACT_DIR`): semilla, misión/nivel, facción, palabras de elección, rastro, estado inicial/final y caso reducido. GitHub Actions sube los archivos si falla la suite. No se versionan por defecto.
- Para reproducir, copiar el objeto `minimal` o `spec` del JSON en la variable `QA_CASE` y ejecutar el mismo comando, p. ej.:

```sh
QA_CASE='{"seed":1,"mission":"elimination","choices":[0,1,2]}' npm run test:invariants
```

- Reducción delta-debugging de las palabras de elección: elimina bloques y simplifica valores, hasta 80 intentos; cada candidato vuelve a generar las acciones legales en su nueva posición y conserva el código de fallo (o mensaje de excepción). Es una reducción de secuencia, no necesariamente el menor tablero/roster posible. El despliegue se reproduce desde su semilla; no se reduce todavía. Los artefactos permiten promover el fallo a una fixture permanente.

## Primer contraejemplo real

La semilla 303 de supervivencia detectó INV-02 en la [primera ejecución CI](https://github.com/diegosdlc/Turn-Over/actions/runs/46530823852). El rescate liberaba a todos los aliados acumulados al abandonar una casilla. Se conserva la secuencia reducida como regresión y se verifica salida normal y rechazo por escudo. La nueva regla libera uno por salida; el resto permanece congelado y puede rescatarse después.
