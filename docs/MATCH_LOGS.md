# Registro de partidas (testing)

Disponible en campaña y laboratorio, sin activar ningún parámetro. En Cuaderno → Ajustes durante la partida, en Ajustes del menú principal o en los diálogos de resultado/turno perdido, pulsa **Exportar JSON**. Se descarga un JSON con las partidas recientes; adjúntalo al informe de error. Tras una derrota con reinicio automático, también se puede exportar desde Ajustes.

## Contenido

- Identificador, versión del módulo, fecha, nivel, facciones, reglas, configuración de IA, modo y motivo de inicio.
- Despliegue, acciones de combate, movimientos, capturas, destrucciones, intercambios reales y rechazos.
- Estado de piezas, posiciones, obstáculos, evolución, semilla, contador de acciones/rondas y aviso de cierre.
- Inicio de turno, número de acciones legales, turnos perdidos, cierre de casillas, movilidad de ambas bandas en los cierres.
- Búsquedas de IA, resultados, profundidad/tiempo cuando el worker los devuelve, fallos y alternativa de emergencia.
- Resultado de misión, tablas, reinicio, salida al menú y errores JS durante el encuentro.

Los eventos tienen número de secuencia y fecha. `diagnostic.warning` con código `arena-loss-with-immobile-band` identifica una derrota por cierre cuando alguna banda carece de movimientos. Es una señal para revisar, no una modificación de las reglas.

## Almacenamiento y límites

El historial se guarda en localStorage bajo `turn-over:match-logs:v1`, separado de la sesión y la progresión. No se transmite a un servidor ni incluye identidad de usuario. Se conservan hasta ocho encuentros, 300 eventos por encuentro y un máximo aproximado de un millón de caracteres de JSON; se descartan primero los encuentros más antiguos y después los eventos antiguos del actual, con contador `droppedEvents`. Si el almacenamiento falla, el historial de la pestaña puede exportarse en memoria. Una partida reanudada tras recargar se registra como un nuevo segmento con motivo `resumed`; el segmento anterior se conserva dentro de los límites. Se recomienda probar en una sola pestaña por navegador, puesto que el historial local es compartido. Desde QA-006 los nuevos logs incluyen comandos y hashes de replay. Verifica desde el repositorio con `npm run replay -- archivo.json`. Los registros antiguos, reanudados o truncados no constituyen una partida íntegra. Véase [REPLAY.md](REPLAY.md).

Validación: `npm test` (incluye `tests/match-log.test.js`). En navegador, jugar, provocar un turno perdido o reinicio, exportar, recargar y verificar que el encuentro previo sigue disponible. Repetir en laboratorio y comprobar que la progresión de campaña no se modifica.

### Diagnóstico de acciones de IA (QA-002)

`ai.invalid-action` y `ai.no-action` indican resultados que no coinciden con las acciones legales del tablero al aplicarse; `legalCount` distingue una banda inmóvil de una respuesta inválida. `ai.fallback` registra la acción legal finalmente elegida y el origen (`progress`, `emergency`, `first-legal`). `ai.failure` registra fallos del worker y watchdog. Una banda sin acciones legales usa el ciclo de turno perdido/tablas sin volver a lanzar una búsqueda por una respuesta nula. Los mensajes de peticiones anteriores no se reutilizan.

Desde QA-005, el encabezado registra `matchSeed` y `randomVersion`; cada snapshot conserva la semilla maestra y el cursor del cierre. `ai.request` registra `decisionSeed`, y las estadísticas de `ai.result` incluyen modo de presupuesto, nodos y corte. Véase [DETERMINISM.md](DETERMINISM.md).
