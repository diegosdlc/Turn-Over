# Habilidades especiales de facción

## Why

Diferenciar las facciones por sus decisiones tácticas además de su composición inicial: movilidad aérea (Yg Gwol Tsung), control territorial (Tolias Sol) y manipulación temporal (Kundora).

## What Changes

- Añadir habilidades activables durante la fase de juego, sin consumir el movimiento normal del jugador, con cargas y duraciones configurables por encuentro.
- Aplicar el poder a la banda controlada por la facción seleccionada, no al origen artístico de cada pieza reclutada.
- Yg Gwol Tsung: sobrevolar obstáculos, incluidos los cierres definitivos de la arena, sin modificar patrones de movimiento ni aterrizar sobre terreno bloqueado. Tolias Sol: crear obstáculos destructibles. Kundora: retroceder exclusivamente al inicio del último turno propio, deshaciendo también la respuesta rival y los efectos intermedios.
- Integrar reglas, interfaz diegética, guardado, simulación y pruebas de laboratorio en Godot.

## Impact

Afecta a selección/configuración de facción, legalidad de movimientos, obstáculos, ciclo de turnos, IA, guardado, objetivos, editor/laboratorio y presentación de mesa. Se preservan las bandas iniciales, los perfiles de movimiento y evolución, la regla de eliminación inmediata y el jugador primero tras el despliegue. Véanse [faction-selection](../../specs/faction-selection/spec.md), [board-mechanics](../destructible-obstacles-neutral-units/specs/board-mechanics/spec.md), [player-first-deployment](../player-first-deployment/specs/campaign/spec.md) y [optimize-turn-performance](../optimize-turn-performance/proposal.md).

La primera implementación se centra en campaña/encuentros de un jugador. La IA debe entender los efectos y reaccionar a ellos; la activación autónoma de poderes por la IA se decidirá por separado. Multijugador y modo infinito procedural quedan como extensiones futuras, no dependencias del MVP. Los parámetros iniciales son hipótesis de playtesting, no balance definitivo.

Estado: propuesta; no hay implementación todavía.
