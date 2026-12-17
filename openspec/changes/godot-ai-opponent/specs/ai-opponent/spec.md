# Especificación — rival IA en Godot

## Requisitos

### R1 — Un solo motor de reglas
El rival MUST consultar las acciones legales del mismo motor que usa el jugador y MUST ejecutar sus movimientos mediante el ciclo de combate autoritativo.
- **Dado** un turno enemigo con captura y destrucción disponibles, **cuando** la IA decida, **entonces** ejecutará exactamente una acción legal, incluyendo el tipo de ataque correcto.
- **Dado** un turno sin movimientos legales, **cuando** se resuelva, **entonces** respetará omisión de turno, tablas y condiciones terminales sin movimiento inventado.

### R2 — Campaña y perfiles
Las cuatro misiones MUST cargar desde CSV profundidad, aleatoriedad, retardo, agresividad y perfil de evaluación; los cinco perfiles MUST validarse y mantenerse editables en sus CSV.
- **Dado** `tutorial-04`, **cuando** el rival evalúe, **entonces** priorizará la eliminación antes de alcanzar el contador de supervivencia, según el perfil aggressive y aggression configurados.
- **Dado** una fila con perfil inexistente o parámetro inválido, **cuando** se cargue el contenido, **entonces** se mostrará un error de validación explícito.

### R3 — Decisión táctica
La IA MUST usar una búsqueda minimax acotada con poda alfa-beta y salida legal de reserva. MUST respetar victoria por eliminación, escolta, captura del rey y supervivencia.
- **Dado** un presupuesto insuficiente, **cuando** termine la búsqueda, **entonces** devolverá la mejor acción completamente evaluada o una alternativa legal válida, sin bloquear la partida.

### R4 — Turnos, ciclo de vida y control
En juego normal el rival SHOULD jugar automáticamente solo durante su turno; el laboratorio MUST conservar un modo de control manual de ambas bandas.
- **Dado** un turno rival en curso, **cuando** el usuario reinicie, cargue o salga al menú, **entonces** el cálculo anterior MUST quedar invalidado y no mover una pieza de la sesión nueva.
- **Dado** una partida guardada durante un turno rival, **cuando** se restaure, **entonces** habrá como máximo una acción automática por turno y se respetarán las reglas de victoria.

### R5 — Compatibilidad web
La IA MUST funcionar en Godot 4.8 Compatibility y navegador sin hilos obligatorios ni acceso externo. El cálculo MUST preservar la respuesta de la interfaz y el render.
- **Dado** una misión de alta profundidad, **cuando** se ejecute en una preview Pages, **entonces** la mesa continuará respondiendo, no habrá errores de consola y la decisión respetará el presupuesto.

### R6 — Dificultad
El nivel MUST conservar su configuración base de dificultad. Cualquier ajuste visible para el usuario MUST tener semántica definida y guardarse al reanudar, sin sobrescribir los CSV.
- **Dado** una misión con perfil táctico distinto, **cuando** se cambie dificultad, **entonces** el perfil y el objetivo seguirán siendo los de la misión salvo que exista una opción explícita documentada para modificarlos.
