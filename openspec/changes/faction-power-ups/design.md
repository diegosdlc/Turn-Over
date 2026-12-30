# Diseño técnico propuesto

## Contrato de balance inicial

| Facción (ID) | Poder | Cargas por encuentro | Duración |
| --- | --- | --- | --- |
| Yg Gwol Tsung (`yellow`) | Sobrevuelo | 1 | 2 turnos propios |
| Tolias Sol (`red`) | Creación de obstáculo | 3 | Hasta su destrucción |
| Kundora (`green`) | Retroceso temporal | 2 | Una ronda inmediatamente anterior |

Los tres poderes son voluntarios y gratuitos en términos de turno; no consumen puntos de despliegue. Las cantidades son configurables; se reinician al comenzar un encuentro y no se acumulan en campaña ni en futuros encuentros procedurales. Las cargas del poder son independientes de las habilidades de evolución. El poder se resuelve por bando y facción seleccionada; una pieza reclutada mantiene su origen visual pero recibe el poder de la banda que la controla.

## Arquitectura

- Centralizar definición, consultas de disponibilidad, validación y aplicación de poderes en lógica de combate, sin depender de nodos 3D. Usar IDs estables de facción y acción. Lo que se muestra como disponible debe coincidir con la legalidad del motor. El comando gratuito es atómico, idempotente frente a inputs repetidos y no pasa por la resolución de un movimiento de pieza.
- Trabajar sobre [CombatState](../../../game/core/combat_state.gd), [MovementRules](../../../game/core/movement_rules.gd) y [TurnEngine](../../../game/core/turn_engine.gd); separar cargas, efectos y datos temporales de la evolución de piezas. Las simulaciones de la IA y `Arena` deben observar el sobrevuelo y el terreno real. Evitar copiar historial dentro de cada `fork()` de minimax o sonda de cierre.
- El poder solo se puede activar en fase `play`, en turno propio y con la mesa estable; sin acciones o animaciones pendientes ni IA calculando/aplicando una respuesta. Kundora tiene una excepción acotada para ofrecer deshacer derrota antes de aceptarla; nunca puede revertir un encuentro confirmado.
- Interfaz diegética localizada, con cargas y turnos restantes, selección/cancelación de destino para Tolias Sol y acción explícita de confirmación de Kundora. No fijar todavía forma, iconografía o ubicación del objeto físico. Usar controles táctiles y ratón; mantener accesible en 16:9 y 9:16.
- Exponer los parámetros al laboratorio/editor para reproducir escenarios y desactivar poderes en niveles concretos si procede; no utilizar el guardado real en pruebas del editor.

## Yg Gwol Tsung

El efecto modifica el bloqueo de la trayectoria, no su geometría ni los destinos: una torre, reina o alfil podrá continuar su línea por encima de obstáculos ordinarios (permanentes y destructibles) y de las casillas cerradas por la arena (`encroachment`); el alfil evolucionado mantiene sus reglas de rebote. Rey, peón y caballo conservan su alcance actual; el caballo ya salta. No se atraviesan piezas activas por este poder ni se altera la regla de prisioneros. No se puede aterrizar sobre terreno ocupado por un obstáculo; la acción normal de destruir un obstáculo alcanzable sigue siendo válida porque se elimina antes de ocupar la casilla. No concede inmunidad a trampas ni permite permanecer en una casilla cuando se cierra; el cierre conserva sus reglas de destrucción y no puede destruirse ni reabrirse mediante el poder.

El efecto empieza en el turno de activación y expira al finalizar el segundo turno propio (valor por defecto), incluyendo turnos omitidos; el turno rival no consume duración. No concede un movimiento extra. Si se amplían las cargas, no apilar duración ni reactivar mientras esté activo. El sobrevuelo de cierres definitivos es una ventaja central de la facción y está confirmado. Las consultas de movilidad, simulación y conectividad de la arena deben distinguir la capacidad temporal de atravesar cierres de la posibilidad de aterrizar y de la movilidad disponible al expirar el efecto; el poder no debe dejar una partida irresoluble por habilitar cierres que solo son transitables temporalmente.

## Tolias Sol

Colocar uno por turno propio sobre casilla interior libre, sin pieza activa, prisionero, bandera, otro elemento de terreno ni destino de cierre anunciado. Proteger las zonas objetivo/de entrega y de despliegue; verificar la ruta necesaria a objetivos y evitar bloqueos artificiales de conectividad o movilidad mediante una sonda no mutante (reutilizar/ajustar [Arena](../../../game/core/arena.gd)). La política exacta de conectividad se probará en todos los tipos de misión; no impedir tácticas locales lícitas por una restricción excesiva. No cancelar, posponer ni gastar la semilla de un cierre anunciado por crear terreno.

El obstáculo utiliza el contrato destructible ordinario y un ID único reproducible, nunca el tipo de cierre permanente. No cambia el contador de acciones/rondas, no activa neutrales ni resuelve cierres. Solo la colocación válida consume carga; cancelar o destruir un obstáculo ya creado no recupera cargas. La validación no puede habilitar movimiento ilegal por cambio de terreno.

## Kundora

La unidad de retroceso es el último turno propio completo, no un movimiento individual de la IA ni un historial navegable. Como el jugador empieza siempre, el punto de restauración es el inicio del último turno propio efectivamente transcurrido. Al activarlo en el siguiente turno propio, se deshacen su movimiento y la respuesta rival (incluidos pasos neutrales, cierres y saltos de turno intermedios). Si no hubo respuesta rival por resultado terminal o salto, se restaura igualmente el punto anterior correspondiente. Antes de jugar el primer turno no hay destino válido.

- Capturar un único checkpoint lógico al inicio de cada turno propio, antes de acciones del jugador, y promoverlo a destino de deshacer cuando ese turno termina. Si se necesita una candidata en curso, es temporal; máximo un checkpoint elegible y una candidata, sin histórico. No sobrescribir por acciones gratuitas, selección de pieza o repintado. Tras restaurar, invalidar el destino consumido y crear un nuevo punto inicial; solo se puede volver a activar después de jugar otro turno propio. Nunca retroceder más atrás por pulsaciones sucesivas.
- Reutilizar `CombatState.snapshot()/restore()`: unidades (IDs, posición, orientación, capturas, reclutamientos, escudos, evolución), terreno, banderas y puntuación, contadores, turno, resultado, aviso y semilla de cierre y cualquier campo futuro mutable relevante. Revisar la cobertura efectiva de los snapshots; guardar una copia profunda, no referencias vivas. Restaurar en estado jugable del jugador y limpiar selección/acciones pendientes.
- Mantener gasto del poder temporal fuera del checkpoint restaurable para impedir recuperar cargas. No revertir progreso confirmado de campaña, fase de despliegue, selección de facción ni preferencias de UI. No restaurar la escena 3D desde memoria: reconstruir/sincronizar a partir de estado lógico.
- En [rules_lab.gd](../../../game/scenes/rules_lab.gd), invalidar búsquedas de IA (`ai_generation`) y callbacks/animaciones obsoletos antes de restaurar, sin disparar avance de nivel ni duplicar efectos o recompensas. No incrementar rondas ni consumir un movimiento por activar la habilidad. Garantizar coherencia frente a resultados terminales: derrota puede ofrecer deshacer antes de confirmarse; victoria sigue el flujo normal y no se permite revertir después de confirmar. La presentación de la derrota debe adaptarse sin alterar la adjudicación inmediata por eliminación del motor.
- [SessionStore](../../../game/systems/session_store.gd) valida actualmente el tamaño exacto de snapshot y versión. Diseñar una evolución explícita del esquema con migración de guardados anteriores (sin inventar historial inexistente); conservar cargas, duración, uso por turno, checkpoint elegible y candidata si procede para que recargar no regale nuevos usos. El estado de guardado y simulación no incluirá referencias de escena ni snapshots recursivos. Un guardado de otra partida, checkpoint corrupto o incompatible no puede provocar un retroceso.

## Riesgos y evolución futura

- Sobrevuelo gana valor en escenarios cerrados o de banderas; probar tránsito, rebotes, duración y la interacción con cierres de arena y su prueba de conectividad.
- Obstáculos gratuitos pueden dominar supervivencia y bloquear escoltas/banderas. Medir victorias, duración y colocaciones rechazadas, así como su interacción con neutrales y zona de cierre.
- Retroceso aporta información del rival y puede modificar pérdidas y resultados. Probar igualdad lógica y semilla al repetir la misma secuencia; una búsqueda IA limitada por tiempo puede elegir distinto, por lo que la prueba determinista debe fijar presupuesto/semilla. Evitar regresiones de memoria y tiempo de IA, en especial junto al cambio de optimización de turnos.
- Mantener la regla de omisión automática por falta de movimientos para el MVP; no habilitar una ventana extra de rescate con poderes antes del salto sin una decisión específica de diseño. Validar que el flujo no se bloquee.
- Modo infinito: cargas por encuentro, sin historial interencuentro; el generador deberá garantizar que las misiones sean resolubles sin requerir poderes y variar densidad de obstáculos. Medir balance por semilla y tipo de misión antes de introducirlo.
- Multijugador: pendiente de diseño, particularmente retroceso y revelación de decisiones rivales. No asumir permiso para deshacer acciones ajenas; analizar ejecución autoritativa, sincronización, prevención de doble activación y reglas competitivas/consentimiento. La activación autónoma de poderes por IA y las variantes competitivas no forman parte del alcance de esta primera implementación.
