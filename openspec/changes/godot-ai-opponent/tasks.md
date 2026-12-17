# Tareas — integración de IA en Godot

- [ ] Auditar parámetros y evaluación del `src/ai/AIController.js` frente a los contratos de combate Godot.
- [ ] Incorporar `ai-profiles.txt` y parámetros `ai_*` a la carga/validación `CampaignContent` sin duplicar datos.
- [ ] Implementar simulación aislada, scoring por objetivo y minimax alfa-beta/iterative deepening, con fallback legal y aleatoriedad reproducible.
- [ ] Resolver cálculo por frames o mecanismo Web compatible con presupuesto, cancelación y ausencia de bloqueos.
- [ ] Integrar turno automático y modo QA manual en `rules_lab.gd`; preservar reinicio, carga, menú y alternancia de turno.
- [ ] Implementar ajuste de dificultad Godot con semántica y persistencia definidos, preservando los perfiles y el balance por nivel.
- [ ] Validar eliminación, escolta, captura y supervivencia; captura/destrucción, escudo, piezas congeladas, cierre de tablero y turnos omitidos.
- [ ] Añadir pruebas deterministas por nodos y regresión de paridad, tests Godot headless y smoke de navegador.
- [ ] Verificar CI, despliegue /preview/pr-N/, estabilidad de entrada y rendimiento en navegador; documentar resultados y limitaciones.
- [ ] Actualizar `game/README.md`, documentación de balance y estado del proyecto tras las pruebas.
