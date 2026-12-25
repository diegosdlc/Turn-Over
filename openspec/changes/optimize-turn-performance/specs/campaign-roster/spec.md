# Banda de campaña

## ADDED Requirements

### Requirement: Capacidad compartida de la banda
La campaña SHALL limitar a diez el total de piezas transferidas al siguiente nivel, sumando supervivientes, reservas sin desplegar y reclutas aceptados. Se conservan las reglas de bajas, evolución y presupuesto por oleada.

#### Scenario: Diez piezas exactas
- **WHEN** sobreviven seis piezas, quedan dos sin desplegar y hay dos capturas reclutables
- **THEN** las diez pasan al siguiente nivel sin solicitar sustituciones.

#### Scenario: Exclusiones
- **WHEN** el encuentro incluye piezas destruidas, un rey de misión, neutrales o banderas
- **THEN** esos elementos no consumen plazas ni se ofrecen como reclutas.

### Requirement: Sustituciones elegidas por el jugador
El juego SHALL ofrecer la elección tras ganar y antes del siguiente despliegue si los candidatos superan el límite. El jugador puede rechazar capturas y conservar su banda existente cuando esta cabe en diez plazas.

#### Scenario: Banda llena
- **WHEN** seis supervivientes y cuatro reservas pueden incorporar dos capturas
- **THEN** el jugador puede conservar las diez piezas o elegir una o dos sustituciones concretas, incluso de supervivientes.

#### Scenario: Varias capturas para una plaza
- **WHEN** hay nueve piezas propias y tres posibles reclutas
- **THEN** el jugador elige qué recluta ocupa la plaza libre y qué piezas sustituir si acepta más, sin descartes automáticos por orden de captura.

#### Scenario: Continuación sin transición de banda
- **WHEN** termina el entrenamiento, se pierde el encuentro o se gana el último nivel
- **THEN** se mantiene el flujo propio de cada caso sin abrir una selección de reclutas.

### Requirement: Continuidad de la selección
El sistema SHALL conservar una selección pendiente entre sesiones y aplicar una única vez la banda confirmada al continuar.

#### Scenario: Interrupción antes de confirmar
- **WHEN** se guarda y reanuda una elección sin confirmar
- **THEN** se recuperan las opciones y decisiones pendientes sin aplicar descartes ni duplicar evoluciones.

#### Scenario: Reinicio del nivel siguiente
- **WHEN** el jugador confirma la selección y reinicia el nuevo encuentro
- **THEN** vuelve a desplegar la banda confirmada con los mismos identificadores y evoluciones.

#### Scenario: Guardado antiguo con exceso
- **WHEN** se carga una partida anterior con más de diez piezas propias
- **THEN** se conserva el encuentro en curso y la siguiente transición permite al jugador reducir la banda sin pérdidas automáticas.
