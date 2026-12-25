# Rendimiento de los turnos

## ADDED Requirements

### Requirement: Cierres deterministas
El motor SHALL mantener el conjunto ordenado de candidatas, la semilla, el aviso y el resultado del cierre para el mismo estado y acción.

#### Scenario: Casilla avisada ocupada
- **WHEN** una unidad ocupa la casilla avisada antes del cierre
- **THEN** se revalida el cierre y se obtiene el mismo resultado de bajas, victoria y aviso siguiente que en la resolución de referencia.

#### Scenario: Protección de objetivos
- **WHEN** hay una ruta de escolta, una meta neutral, una bandera o zonas de entrega
- **THEN** la optimización respeta las mismas restricciones de conectividad, movilidad y exclusión de casillas que las reglas vigentes.

### Requirement: Búsqueda cooperativa y aislada
La IA SHALL permitir actualizar la escena durante la búsqueda y evitar que una simulación modifique la partida real.

#### Scenario: Búsqueda con cierres activos
- **WHEN** una operación de búsqueda supera el presupuesto cooperativo de 4 ms
- **THEN** se ofrece una oportunidad de procesar el siguiente fotograma en el siguiente punto de control interno y se verifica que la búsqueda sigue vigente antes de continuar.

#### Scenario: Cancelación
- **WHEN** se reinicia el encuentro durante una búsqueda
- **THEN** la respuesta anterior no mueve piezas ni modifica la moneda de la nueva partida.

#### Scenario: Paridad por nodos
- **WHEN** se usan la misma posición, semilla, dificultad y límite de nodos
- **THEN** coinciden la acción elegida y el estado de referencia, sin mutaciones en la partida real.

### Requirement: Evaluación reproducible
El equipo SHALL comparar la referencia y cada optimización con las mismas posiciones, dispositivo, configuración y versión de Godot.

#### Scenario: Sesión prolongada
- **WHEN** se prueban campañas de 5 y 20 niveles con banda completa, aperturas del libro, audio y reinicios
- **THEN** se registran intervalos de fotograma durante la moneda, profundidad, nodos, memoria y objetos tras regresar a la misma vista.

#### Scenario: Escenario único del editor
- **WHEN** se carga un borrador de un nivel
- **THEN** puede jugarse de forma aislada y no altera el progreso de campaña.
