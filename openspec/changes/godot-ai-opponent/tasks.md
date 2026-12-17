# Tareas — integración de IA en Godot

- [x] Auditar parámetros y evaluación del `src/ai/AIController.js` frente a los contratos de combate Godot.
- [x] Incorporar `ai-profiles.txt` y parámetros `ai_*` a la carga/validación `CampaignContent` sin duplicar datos.
- [x] Implementar simulación aislada, scoring por objetivo y minimax alfa-beta/iterative deepening, con fallback legal y aleatoriedad reproducible.
- [x] Resolver cálculo por frames o mecanismo Web compatible con presupuesto, cancelación y ausencia de bloqueos.
- [x] Integrar turno automático y modo QA manual en `rules_lab.gd`; preservar reinicio, carga, menú y alternancia de turno.
- [x] Implementar ajuste de dificultad Godot con semántica y persistencia definidos, preservando los perfiles y el balance por nivel.
- [ ] Validar eliminación, escolta, captura y supervivencia; captura/destrucción, escudo, piezas congeladas, cierre de tablero y turnos omitidos.
- [ ] Añadir pruebas deterministas por nodos y regresión de paridad, tests Godot headless y smoke de navegador.
- [ ] Verificar CI, despliegue /preview/pr-N/, estabilidad de entrada y rendimiento en navegador; documentar resultados y limitaciones.
- [ ] Actualizar `game/README.md`, documentación de balance y estado del proyecto tras las pruebas.

Se añadieron pruebas Godot y navegador; las tareas de validación siguen abiertas hasta disponer de resultados CI y preview. El control manual se mantiene para QA.
