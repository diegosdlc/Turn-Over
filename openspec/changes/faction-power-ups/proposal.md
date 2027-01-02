# Habilidades especiales de facción

## Why

Diferenciar las facciones por sus decisiones tácticas además de su composición inicial: movilidad aérea (Yg Gwol Tsung), control territorial (Tolias Sol) y manipulación temporal (Kundora).

## What Changes

- Añadir habilidades activables durante la fase de juego, sin consumir el movimiento normal del jugador, con cargas y duraciones configurables por encuentro.
- Aplicar el poder a la banda controlada por la facción seleccionada, no al origen artístico de cada pieza reclutada.
- Yg Gwol Tsung: sobrevolar tanto obstáculos (incluidos los cierres definitivos) como piezas de cualquier bando, sin modificar patrones de movimiento ni reglas de destino. Tolias Sol: crear obstáculos destructibles en casillas libres sin función específica. Kundora: retroceder exclusivamente al inicio del último turno propio, deshaciendo también la respuesta rival y los efectos intermedios, únicamente mientras la batalla siga activa.
- Ofrecer un ajuste global persistente para activar o desactivar las habilidades, sin restablecer cargas ni saltarse las restricciones de misión.
- Integrar controles físicos junto al tablero que muestren el poder y sus cargas: reloj de arena giratorio con números en ambas bases (Kundora), obstáculos de reserva colocables como en despliegue (Tolias Sol), y ficha de alas con alas y levitación en las piezas al activarse (Yg Gwol Tsung). Integrar reglas, guardado, simulación y pruebas de laboratorio en Godot.

## Impact

Afecta a selección/configuración de facción, legalidad de movimientos, obstáculos, ciclo de turnos, IA, guardado, objetivos, editor/laboratorio y presentación de mesa. Se preservan las bandas iniciales, los perfiles de movimiento y evolución, la regla de eliminación inmediata y el jugador primero tras el despliegue. Véanse [faction-selection](../../specs/faction-selection/spec.md), [board-mechanics](../destructible-obstacles-neutral-units/specs/board-mechanics/spec.md), [player-first-deployment](../player-first-deployment/specs/campaign/spec.md) y [optimize-turn-performance](../optimize-turn-performance/proposal.md).

La primera implementación se centra en campaña/encuentros de un jugador. Los poderes son exclusivos del jugador en esta entrega; la IA debe entender los efectos y reaccionar a ellos, pero no puede activarlos. Su uso por la IA se estudiará por separado. Multijugador y modo infinito procedural quedan como extensiones futuras, no dependencias del MVP. Los parámetros iniciales son hipótesis de playtesting, no balance definitivo.

Estado: implementación en desarrollo y validación.
