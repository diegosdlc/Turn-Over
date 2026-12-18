# Especificación futura (borrador)

Los siguientes requisitos son candidatos para una futura aprobación; no son requisitos del runtime actual.

## ADDED Requirements

### Requirement: Grafo de campaña configurable
El gestor SHALL admitir bifurcaciones, convergencias y múltiples finales mediante configuración, sin requerir modificaciones del motor de combate.

#### Scenario: Ruta alternativa
- **WHEN** una misión concluye con dos rutas de elección habilitadas
- **THEN** el jugador puede seleccionar una ruta y la misión siguiente se carga por su ID.

#### Scenario: Convergencia
- **WHEN** dos rutas distintas alcanzan la misma misión
- **THEN** cada partida conserva su recorrido previo y la banda correspondiente.

### Requirement: Transiciones condicionadas
El gestor SHALL evaluar condiciones declarativas validadas sobre el resultado y contexto de la campaña, sin ejecutar código configurable.

#### Scenario: Condición no satisfecha
- **WHEN** una transición requiere una condición que no se cumple
- **THEN** esa transición no se ofrece ni se ejecuta.

### Requirement: Persistencia de decisiones
El gestor SHALL persistir la ruta confirmada y permitir reanudar guardados compatibles sin repetir decisiones ni perder la banda heredada.

#### Scenario: Reanudar una elección confirmada
- **WHEN** se carga una partida tras confirmar una ruta
- **THEN** se respeta la transición guardada y se conserva la progresión correspondiente.

### Requirement: Validación y regresión
El catálogo SHALL rechazar referencias inexistentes, ciclos y niveles desconectados y mantener la compatibilidad con la campaña lineal existente.

#### Scenario: Campaña original
- **WHEN** las transiciones originales se migran como enlaces incondicionales
- **THEN** la progresión y el comportamiento de los cuatro niveles originales permanecen equivalentes.
