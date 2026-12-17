# Rival de IA en Godot

## Por qué
La versión Godot 4.8 es ya la presentación principal (mesa 3D), pero sus encuentros de campaña se juegan todavía con control manual de ambos equipos. El rival Minimax de JavaScript y la configuración de los cuatro niveles siguen en el repositorio y deben recuperarse sin duplicar la lógica de juego ni renunciar a Web.

## Alcance
- Rival automático en combate para la banda enemy, manteniendo el control manual de ambos equipos disponible en QA.
- Portar Minimax con poda alfa-beta, profundización iterativa, jugadas legales, simulación y evaluación ligada a las cuatro condiciones de victoria.
- Conservar los perfiles balanced, defensive, interceptor, hunter y aggressive de `balance/ai-profiles.csv` y los parámetros por nivel de `balance/levels.csv` (depth, randomness, think delay, aggression y profile).
- Permitir configurar dificultad de forma visible en el flujo Godot sin alterar los CSV canónicos; la selección de usuario, si se expone, debe ser un modificador documentado y no sustituir el balance de cada misión.
- Responder a cambios de turno, victorias, ausencia de movimientos, reinicio, menú, guardado y reanudación; despliegue rival solo si se define y prueba explícitamente, sin romper el sistema existente.
- Pruebas Godot y navegador con turnos reales, comportamiento por objetivo y presupuestos de ejecución.

## Fuera de alcance
- Reescribir las reglas de movimiento/victoria o mantener un segundo motor independiente.
- Añadir servicios de IA remotos ni exigir conexión a Internet.
- Cambiar los CSV de balance hasta disponer de pruebas de regresión.

## Dependencias
`game/core/combat_state.gd`, `movement_rules.gd`, `turn_engine.gd`, `victory.gd`, `game/content/campaign_content.gd`, `game/scenes/rules_lab.gd`, `game/render/table_book.gd`, `src/ai/AIController.js` y los CSV raíz.
