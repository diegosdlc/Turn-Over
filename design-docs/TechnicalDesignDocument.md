# Technical Design Document — Turn Over

- Estado: Borrador de documentación del juego existente; decisiones nuevas pendientes de aprobación.
- Versión: 0.1
- Plantilla de origen: [Game Design Toolkit @ 53c38e8](https://github.com/diegosdlc/game-design-toolkit/tree/53c38e88dfa88249a5a028c9f482478010195c58)
- Baseline: [Turn Over @ f35cf97](https://github.com/diegosdlc/Turn-Over/tree/f35cf972292074aae1a9124a1fab537c1d6e18dc)
- Revisión: 2026-12-26

## 1. Contexto y restricciones
Actual: HTML/CSS/JavaScript modular, Node para tests, sitio estático GitHub Pages. Web oficial, escritorio y móvil en navegador. Objetivo propuesto: Godot 4.8 estable + GDScript + Compatibility/WebGL 2 + export web monohilo, siguiendo la arquitectura de [Wyrmalist](https://github.com/diegosdlc/Wyrmalist). No sustituir web por aplicación nativa. Licencias y matriz mínima de hardware pendientes.

## 2. Arquitectura
Actual: src/core (GameState, rules, TurnEngine, evolución, campaña), src/ai, src/content, src/render, src/systems y controlador src/main.js. El motor y la IA comparten la transición autoritativa.
Objetivo: proyecto en game/project.godot; lógica pura GDScript separada de escenas Node2D/Control y adaptadores de plataforma. Una sola fuente de reglas; UI recibe estados/eventos; IA busca sobre copia de estado. Plan y mapa de módulos en [GodotMigrationPlan.md](GodotMigrationPlan.md).

## 3. Sistemas técnicos

| Sistema | Responsabilidad | Interfaces / datos | Riesgos |
| --- | --- | --- | --- |
| Core | Acciones legales, turnos, cierre, victoria, campaña | Estado/comandos/eventos | Divergencia semántica |
| IA | Minimax, despliegue, perfiles y fallback | Mismo motor, búsqueda por presupuesto | Bloqueo del frame en web |
| Content | Niveles, facciones y datos | CSV con IDs estables | Importación/exportación y validación |
| UI/entrada | Tablero proyectado, cuaderno, interacción táctil | Escenas Control/Node2D | Alineación, responsive |
| Audio | Música y mute | Adaptador de audio | Autoplay y foco |
| Persistencia | Sesión, campaña, opciones | JSON versionado, almacenamiento local | Migración, pérdida de datos |
| QA | Replays, invariantes, pruebas browser/headless | Fixtures compartidas | Falsas equivalencias |

## 4. Datos y persistencia
[balance/](../balance/) tiene seis CSV (cinco productivos y preset de pruebas); [locales/texts.csv](../locales/texts.csv) conserva claves, ES/EN, descripciones, parámetros y género. Mantener edición sin tocar código. Sesiones schema 7 con compatibilidad 6; migrar claves legacy, progreso, ajustes y estado desde localStorage sin borrar originales; user:// en nativo y web con IndexedDB o adaptador equivalente. Previews aisladas por ruta/namespace. Replay v1 con motor versionado, JSON canónico y hashes; [REPLAY](../docs/REPLAY.md) y [DETERMINISM](../docs/DETERMINISM.md) definen contratos existentes.

## 5. Rendimiento y recursos
Medir baseline JS y Godot en los mismos dispositivos, carga fría/caliente, tamaño comprimido, memoria, p95 de frame y búsqueda, profundidad y fallback. Web sin hilos requiere búsqueda cooperativa o alternativa validada; no bloquear interacción. Umbrales propuestos en el plan, por confirmar tras baseline.

## 6. Seguridad y privacidad
Sin backend ni autenticación requeridos para el juego actual. Validar CSV, guardados y replays importados; no ejecutar hooks desde datos. Sin permisos innecesarios, no añadir telemetría ni enviar datos locales sin decisión explícita. Evitar credenciales en export presets.

## 7. Herramientas y pipeline
OpenSpec, GitHub, Node tests del legado; Godot headless y export templates fijadas para futuro CI. Reutilizar patrón de Wyrmalist para previews por rama y PR sin cambiar la publicación estable hasta paridad. Desarrollo desde tablet mediante GitHub y editor Godot Android; validar importación/editor. iOS requiere macOS/Xcode/firma.

## 8. Pruebas y observabilidad
[QA roadmap](../docs/QA_ROADMAP.md), [invariantes](../docs/INVARIANTS.md), replays y logs se conservan como referencia. Comparación diferencial JS/GDScript, tests headless y smoke tests reales en navegador; pruebas físicas obligatorias para declarar soporte móvil. No confundir compilación con validación.

## 9. Decisiones y alternativas

| ID | Decisión | Alternativas | Justificación | Estado |
| --- | --- | --- | --- | --- |
| TD-001 | Web como distribución oficial | Solo app nativa | Preservar acceso actual | Requisito |
| TD-002 | Godot 4.8/GDScript/Compatibility | Mantener JS, otro motor | Stack común y export web | Propuesta |
| TD-003 | Migración paralela y reversible | Reemplazo inmediato | Conservar producción y baseline | Propuesta |
| TD-004 | Búsqueda cooperativa web | Worker externo, hilos | Evitar bloqueo sin cabeceras especiales | Propuesta; benchmark decide |
| TD-005 | CSV y claves estables | Datos hardcodeados | Iteración de diseño y continuidad | Requisito existente |

## 10. Trazabilidad OpenSpec
[Propuesta de migración](../openspec/changes/godot-migration/proposal.md), [diseño](../openspec/changes/godot-migration/design.md), [tareas](../openspec/changes/godot-migration/tasks.md), [requisitos](../openspec/changes/godot-migration/specs/godot-migration/spec.md). Los contratos detallados actuales permanecen en docs/; OpenSpec se incorpora progresivamente, sin afirmar que todo el legado esté ya especificado.

## 11. Campaña extensible — TD-006

La definición canónica de cada encuentro sigue en los CSV de `balance/`. `game/core/campaign.gd` valida la topología lineal de `level_id`/ `next_level_id`, y `game/content/campaign_content.gd` construye la definición y expone el catálogo ordenado. El controlador no enumera niveles: consulta el catálogo para el selector, inicio, progresión, reanudación y guardado. No se modifica la lógica de combate o IA para introducir contenido nuevo.

Un nivel adicional se integra añadiendo sus filas de configuración y conectando su predecesor. Se rechazan cadenas incompletas, ciclos, múltiples raíces y referencias a niveles que no sean de campaña. Los guardados conservan los IDs y el estado del encuentro; al reanudar se resuelve su sucesor actual. El editor futuro podrá generar estas configuraciones sin cambiar el motor. La ramificación narrativa requerirá ampliar el contrato; no se implementa todavía.

OpenSpec: [campaña extensible](../openspec/changes/extensible-campaign/proposal.md), [diseño](../openspec/changes/extensible-campaign/design.md), [requisitos](../openspec/changes/extensible-campaign/specs/campaign-catalogue/spec.md), [tareas](../openspec/changes/extensible-campaign/tasks.md).

## 12. Rendimiento de turnos y progresión — TD-007

La [ruta de optimización](../docs/OPTIMIZATION.md) toma como referencia el runtime activo de Godot 4.8 y la exportación web monohilo. Prioriza cierres e IA, copias de estado y banda, actualizaciones de la mesa y carga de recursos. El catálogo de campaña se dimensiona para 5 a 20 niveles. La selección de hasta diez piezas se resuelve entre encuentros, con independencia del presupuesto de despliegue. La generación procedural se estudiará en otro modo.

[Diseño técnico](../openspec/changes/optimize-turn-performance/design.md) · [Requisitos de rendimiento](../openspec/changes/optimize-turn-performance/specs/turn-performance/spec.md) · [Requisitos de banda](../openspec/changes/optimize-turn-performance/specs/campaign-roster/spec.md).

## 13. Habilidades de facción — Godot

`FactionPowers` valida comandos gratuitos y `CombatState` conserva su estado por encuentro. El vuelo afecta rutas, no destinos; las sondas de cierres no dependen de la movilidad temporal. Los forks de IA copian las cargas y efectos sin historial. La sesión Godot v2 separa el snapshot de combate legado de las cargas y de un checkpoint de retroceso acotado: guarda el mismo archivo local y acepta v1 sin fabricar historial. `TableBoard` presenta objetos de facción y animaciones independientes de coordenadas lógicas. El editor permite parametrizar `factionPowers` por facción en el JSON aditivo. [Diseño OpenSpec](../openspec/changes/faction-power-ups/design.md).
