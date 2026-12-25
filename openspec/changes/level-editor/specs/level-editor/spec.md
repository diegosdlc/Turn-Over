## ADDED Requirements

### Requirement: Edición visual
El editor SHALL permitir crear, duplicar y editar misiones, presupuesto, IA, reserva, formación rival, obstáculos, reyes neutrales y banderas.

#### Scenario: Destino del neutral
- **WHEN** se marcan varias casillas para el rey protegido
- **THEN** la partida muestra la zona y reconoce la llegada a cualquiera de ellas.

#### Scenario: Descarga de banderas
- **WHEN** falta una bandera o una de las dos zonas de descarga
- **THEN** el editor impide probar y exportar la misión de banderas y explica el problema.

### Requirement: Prueba y traslado
El editor SHALL probar con Godot sin modificar el guardado y exportar un paquete reutilizable.

#### Scenario: Volver al diseño
- **WHEN** el diseñador juega y vuelve al editor
- **THEN** recupera la configuración inicial sin cambios de partida.

#### Scenario: Intercambio
- **WHEN** se importa el ZIP exportado
- **THEN** se recuperan las piezas, reglas, zonas, reserva y parámetros de IA.
