# Diseño técnico propuesto

## Contexto

Godot 4.8 comparte la lógica de resolución de las acciones reales y simuladas. El objetivo es conservar esa única transición mientras se reduce su coste. La [ruta](../../../docs/OPTIMIZATION.md) recoge las mediciones y prioridades.

## Decisiones

1. Mantener el recorrido de candidatas por fila y columna y el consumo actual de la semilla. Usar máscaras para el tablero de 8 × 8 y volver a la comprobación completa cuando no se pueda demostrar que un movimiento sigue disponible. Distinguir las casillas vacías del anuncio de la casilla avisada, que puede estar ocupada al resolver el cierre.
2. Mantener en [la IA](../../../game/core/ai_opponent.gd) puntos de cesión y cancelación dentro de los cálculos costosos. Descartar búsquedas obsoletas al cambiar de partida. En tiempo limitado puede variar la profundidad completada. Para probar equivalencia se fija el número de nodos.
3. Separar datos compartidos de solo lectura y estado mutable en [CombatState](../../../game/core/combat_state.gd). Aislar cambios de posición, prisioneros, escudos, banderas, evolución, obstáculos y generador aleatorio. Conservar las reservas en campaña y guardado aunque se omitan de los índices de combate.
4. Separar en [Campaign](../../../game/core/campaign.gd) las piezas propias elegibles y las capturas candidatas. Calcular el resultado tras la victoria y conservar sus IDs. La vista solo propone una selección. Validar capacidad, procedencia e IDs únicos antes de actualizar juntos `carried` y `prior_band` en [el controlador](../../../game/scenes/rules_lab.gd). Hasta entonces se mantiene la victoria pendiente.
5. Versionar [el guardado](../../../game/systems/session_store.gd) si cambia su estructura. Conservar el nivel de origen, los candidatos y la selección pendiente. Al reanudar, restaurar la elección sin repetir evoluciones ni reclutamientos. Para partidas antiguas con más de diez piezas, proponer reducción manual en la próxima transición sin alterar el combate guardado.

## Riesgos y comprobaciones

Comparar contra la resolución actual en tableros estrechos, rebotes del alfil, salto de turno, escolta, rutas neutrales, recogida y entrega de banderas. Probar derrotas, entrenamiento y última victoria sin crear transiciones adicionales. Mantener separados los datos del editor y los de la campaña. Validar las exportaciones web con y sin diagnósticos de pruebas.
