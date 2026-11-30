# Replay verificable (QA-006)

En el juego, Cuaderno → Ajustes → Exportar JSON conserva los diagnósticos existentes y añade un historial de comandos al mismo archivo. Para verificarlo desde un checkout de la versión compatible:

```sh
npm run replay -- turn-over-logs-archivo.json
```

Salida JSON por encuentro: `verified` (todas las transiciones conservadas verificadas), `diverged` (primer paso/seq, comando, hash esperado y real cuando proceda), `partial` (legado, truncado, reanudado, salto de secuencia o acción sin completar), `unsupported` (versión, tabla de costes o hooks no compatibles), `invalid` (estructura ilegible). Código de salida 0 solo si todos verifican, 1 si algún encuentro no verifica, 2 si falla la lectura. Una partida en curso puede verificar su prefijo desde el inicio: `finished:false` no afirma que haya terminado.

## Contrato

- Replay v1, identificador de motor `20261130-qa007-rescue-1` y versión RNG. El encabezado guarda nivel resuelto (tablero, reglas, formación original, obstáculos, despliegue, facciones y perfil IA), tabla de costes, estado inicial completo de lógica y hashes. No consulta los CSV de formación actuales para reconstruir el nivel; valida la tabla de costes local que utiliza el motor de despliegue. Cambios incompatibles requieren incrementar versión de motor y conservar checkout antiguo.
- Cada `replay.step` tiene índice, comando real, hash anterior y posterior; el encabezado guarda contador y hash final. El estado incluye unidades, orientación, evolución, equipo, fase, compromisos, obstáculos, semilla maestra, cursor del cierre, aviso, contadores y resultado. Excluye selección de UI, diálogo de captura sin resolver y metadatos de presentación. El reclutamiento de campaña posterior al resultado se registra como diagnóstico, no como transición de combate.
- Se registran colocación/retiro, confirmación y posiciones efectivas de cada oleada enemiga (no se vuelve a ejecutar la heurística), inicio de combate, acción canónica aplicada, resolución del ciclo (cierre/victoria/pasos/tablas) y resolución inicial de turno. Se comprueba cada fase por separado, sin elegir de nuevo movimientos IA ni esperar animaciones.
- Hash FNV-1a de 64 bits sobre JSON canónico (claves ordenadas, arrays en orden original). Detecta divergencias accidentales, no acredita autenticidad ni es criptográfico. Se compara estado inicial, configuración, cada transición y cola del registro.
- Los límites del registro anterior siguen vigentes; los logs con `droppedEvents>0` se clasifican como parciales, no se reconstruyen a partir de snapshots intermedios. Tras recarga se verifica el segmento reanudado desde su estado inicial, pero se marca parcial respecto al encuentro completo. Los hooks ejecutables de niveles de desarrollo no se serializan ni se ejecutan desde archivos importados; se marcan no compatibles.
- API headless: `MatchLog.begin(level,state)`, `recordReplay(command,state)` justo después de cada transición autoritativa, `replayMatch(match)` o `replayExport(json)`. El futuro simulador QA-009 podrá reutilizarla. La comprobación de decisiones del agente (volver a buscar con presupuesto por nodos), visor gráfico, replay de campaña y pruebas Playwright quedan fuera de QA-006.

Pruebas: `npm test` incluye `tests/replay.test.js`, que ejercita GameApp con dobles de UI, motor de despliegue, captura, supervivencia, tablas, cierres sucesivos, hash alterado, comandos ilegales y archivos parciales.

El motor anterior `20261130-qa006-1` se verifica con su checkout original: QA-007 corrigió el rescate de prisioneros acumulados y cambió la transición lógica.
