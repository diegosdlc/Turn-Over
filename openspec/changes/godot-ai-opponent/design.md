# Diseño — rival de IA Godot

## Fuente de verdad
El estado de combate `CombatState`, `Moves.legal_actions(state)`, `TurnEngine.play(state, action)` y `Victory.result(state)` son autoritativos para jugador y rival. Los nodos de la mesa 3D solo presentan acciones y transiciones. No portar reglas desde JS como una segunda implementación divergente: usar el JS exclusivamente como referencia para las pruebas de paridad.

## Componentes propuestos
1. `game/core/ai_opponent.gd`: elección de una única acción legal, minimax alfa-beta e iterative deepening sobre `state.fork()`. Cada rama se simula a través del ciclo de `TurnEngine.play` para incorporar capturas, evolución, condiciones de victoria, cierre del tablero y saltos de turno.
2. `game/content/campaign_content.gd`: parseo y validación de `ai-profiles.txt` (ya staged) y de las columnas `ai_*` existentes en `levels.txt`; adjuntar la configuración resuelta a cada definición de nivel.
3. `game/scenes/rules_lab.gd`: orquestar un único turno automático cuando `currentTurn == "enemy"`, `phase == "play"` y no exista menú/animación bloqueante. Bloquear clics de movimiento rival mientras calcula, invalidar decisiones obsoletas tras reinicio, retorno al menú o carga.
4. Ajustes del cuaderno o menú 3D: mostrar el estado de la IA y, si se ofrece dificultad manual, definir un selector que modifique parámetros sin desconfigurar el perfil específico de misión. Mantener el modo QA manual.

## Web y rendimiento
El navegador en Compatibility usa ejecución single-thread. Evitar ejecutar una búsqueda de hasta 4 s dentro de un único frame; trocear trabajo en frames o implementar un worker compatible con la exportación Godot, con cancelación y presupuesto. El modo de ensayo reproducible puede usar límite por nodos (la versión JS documenta `searchBudgetNodes`). Nunca bloquear el render ni conservar decisiones aplicables a partidas antiguas. Si se agota el presupuesto, devolver una acción legal de reserva.

## Evaluación y dificultad
Reutilizar los cinco perfiles tácticos y los pesos de material, capturados, movilidad, espacio, objetivo, seguridad de prisioneros, rescate, persecución, amenazas, seguridad del rey, supervivencia, sacrificio, destrucción, centro, desarrollo y rey quieto. Preservar el carácter ofensivo de supervivencia. Tomar `ai_depth`, `ai_randomness`, `ai_think_delay_ms`, `ai_aggression` y `ai_profile` del nivel, sin inventar una calibración nueva.

## Persistencia
La partida debe guardar el estado del turno y los ajustes de dificultad efectivos. Nunca persistir una tarea de búsqueda pendiente: al cargar, calcular desde el estado autoritativo si procede. La semilla y el estado reproducible del combate se mantienen inalterados.

## Verificación
Paridad de legalidad, evaluación de objetivos y decisiones controladas con JS; pruebas de escenario por victoria y alternancia; prueba de reanudación en turno enemigo; checks de headless y Pages browser smoke (sin bloqueos, errores ni cambios de rutas). La implementación solo se considera integrada con CI y preview de la PR verificados.
