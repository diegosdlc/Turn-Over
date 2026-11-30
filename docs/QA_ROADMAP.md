# Turn Over — Auditoría técnica y plan de calidad

Fecha: 2026-11-30. Baseline auditada: [`9ec8a69`](https://github.com/diegosdlc/Turn-Over/tree/9ec8a6991ba6df9ab274ab74fa9a11848ca4ba57).
Estado: propuesta de trabajo; ninguna tarea se considera resuelta por documentarla.

## 1. Diagnóstico

La arquitectura modular, el generador de acciones compartido, el balance mediante CSV, los cinco perfiles de IA, los escenarios de prueba, el registro de partidas y los 29 archivos de tests son una buena base. La complejidad de las interacciones crece más rápido que su validación integral. No se recomienda reescribir el juego ni sustituir Minimax sin datos.

Valoración cualitativa (1–5, no medición): arquitectura 4, balance configurable 4, pruebas unitarias 4, robustez 3, estrategia IA 2, validación de partidas completas 1, reproducibilidad 2.

Alcance: revisión estática del repositorio; no se ejecutó el navegador, npm test ni simulaciones. Se distinguen defectos observados en el código, riesgos por validar e hipótesis de diseño. El CSV vigente prevalece sobre documentación histórica. Los antiguos laboratorios fueron retirados del selector; el actual modo Pruebas de campaña usa presets CSV (véase [MECHANICS_LABS.md](MECHANICS_LABS.md)). Las nuevas fixtures tácticas no requieren reintroducir laboratorios en producción.

### Hallazgos

| ID | Prioridad | Tipo | Hallazgo y evidencia |
|---|---|---|---|
| AUD-01 | P0 | Defecto estático | [main.js, recepción del worker](https://github.com/diegosdlc/Turn-Over/blob/9ec8a6991ba6df9ab274ab74fa9a11848ca4ba57/src/main.js#L860-L878): aparece `}o` tras la rama de progreso. La o se evalúa como identificador al llegar un resultado final y puede provocar ReferenceError; el watchdog acaba usando progreso previo o fallback. Confirmar con navegador. El test de watchdog inspecciona el código con regex y no ejecuta el handler. |
| AUD-02 | P0 | Divergencia estática | [AIController.js, minimax y simulate](https://github.com/diegosdlc/Turn-Over/blob/9ec8a6991ba6df9ab274ab74fa9a11848ca4ba57/src/ai/AIController.js#L146-L233) no reproduce el ciclo real de [main.js](https://github.com/diegosdlc/Turn-Over/blob/9ec8a6991ba6df9ab274ab74fa9a11848ca4ba57/src/main.js#L710-L771): sin acciones evalúa la hoja en vez de pasar turno o resolver tablas; cierre solo en raíz; orden de cambio de turno diferente y aplicación de captura duplicada. |
| AUD-03 | P0 | Riesgo de bloqueo | [playAiTurn](https://github.com/diegosdlc/Turn-Over/blob/9ec8a6991ba6df9ab274ab74fa9a11848ca4ba57/src/main.js#L886-L936) valida parcialmente las acciones; algunas ramas inválidas registran y retornan sin avanzar. Validar acción completa contra reglas vigentes; recuperación acotada sin repetir indefinidamente una petición nula. |
| AUD-04 | P1 | Riesgo de rendimiento | [levels.csv](../balance/levels.csv): profundidades 4/6/6/10, presupuesto de búsqueda por defecto 4000 ms y watchdog +1000 ms. No sabemos qué profundidad se completa realmente; medir nodos, p50/p95/p99, timeout, fallback y tiempos de respuesta. |
| AUD-05 | P1 | Hipótesis estratégica | [AIController.js](../src/ai/AIController.js) usa proximidad geométrica, material, control central, movilidad, seguridad real y agresividad. Pueden aparecer persecución detrás de paredes, movimientos irrelevantes, rey errante, sacrificios inútiles y escasa coordinación. En supervivencia se usa evaluación especial. |
| AUD-06 | P1 | Riesgo de diseño | [encroachment.js](../src/core/encroachment.js): desde acción 10, se avisa y cierra una casilla; sin candidato válido se concede derrota al jugador, con excepciones por inmovilidad. La conectividad geométrica no asegura rutas legales por pieza. La IA podría ganar por bloqueo en vez de por objetivo. No modificar regla sin datos y decisión de diseño. |
| AUD-07 | P0 | Reproducibilidad | [AIController.js](../src/ai/AIController.js) admite random inyectable, pero por defecto Math.random y aun con randomness=0 hay margen de 8 puntos; el worker no inyecta semilla. Cierre sí tiene semilla persistente. El tiempo real cambia la profundidad. [MatchLog.js](../src/systems/MatchLog.js) retiene 8 encuentros/300 eventos/1M caracteres aprox.; no es replay. |
| AUD-08 | P1 | Riesgo de balance | [GameState.js](../src/core/GameState.js), [DeploymentAI.js](../src/ai/DeploymentAI.js) y [campaign.js](../src/core/campaign.js): roster acumulado, costes evolucionados y cuotas por oleada pueden producir alineaciones inviables, piezas inutilizables, ventaja acumulativa o despliegue bloqueado. |
| AUD-09 | P1 | Cobertura y UX | Faltan pruebas integrales ejecutadas en navegador y simulación masiva. La pausa lógica del motor/IA figura pendiente en CURRENT_WORK. |
| AUD-10 | P2 | Documentación | [levels.csv](../balance/levels.csv) establece 20 rondas de supervivencia (24 puntos jugador frente a 30 rival), mientras documentos históricos citan 8. Revisar referencias normativas, sin modificar valores de balance. |

Configuración de campaña en la baseline:

| Nivel | Objetivo | Presupuesto jugador | Perfil | Prof. máxima | Aleatoriedad |
|---|---|---:|---|---:|---:|
| tutorial-01 | Destrucción | 21 | balanced | 4 | 0.04 |
| tutorial-02 | Escolta | 24 | interceptor | 6 | 0.02 |
| tutorial-03 | Captura | 27 | defensive | 6 | 0.03 |
| tutorial-04 | Supervivencia | 24 | aggressive | 10 | 0 |

## 2. Backlog de implementación

P0 = integridad/bloqueante; P1 = cobertura/diagnóstico; P2 = mejora posterior. Completar en orden salvo dependencias explícitas. Cada tarea debe tener commit independiente, pruebas de regresión, evidencia y actualización de esta tabla. No cerrar una tarea solo porque el código compile.

| Tarea | Prioridad | Estado | Depende de | Entregable / criterio de aceptación |
|---|---|---|---|---|
| QA-001 | P0 | Hecha (CI verde; navegador pendiente QA-008) | — | Corregir el handler del worker (AUD-01); test que falle antes del arreglo y verifique resultado final aplicado exactamente una vez, sin error ni fallback. |
| QA-002 | P0 | Hecha (CI verde; navegador pendiente QA-008) | QA-001 | Validación de acciones IA y fallback acotado (AUD-03); acciones obsoletas, nulas, ilegales y errores del worker no bloquean turno ni alteran estado indebidamente. |
| QA-003 | P0 | Hecha (CI verde; navegador pendiente QA-008) | QA-001 | Extraer transición de combate pura compartida; conservar las reglas, orden de eventos y hooks legítimos. Capturas, rescates, escudos, intercambios, evolución y contadores equivalentes. |
| QA-004 | P0 | Hecha (CI verde; navegador pendiente QA-008) | QA-003 | Unificar victoria, paso de turno, tablas y cierre; pruebas de paridad con búsqueda IA, incluidas rondas de supervivencia y prioridades terminales. Si la proyección profunda aproxima cierres, explicitar modelo y medir error frente a transición exacta. |
| QA-005 | P0 | Hecha (CI verde; navegador pendiente QA-008) | QA-003 | Semillas independientes IA/bot/cierre/despliegue; aclarar semántica randomness=0; modo determinista por nodos. Misma configuración produce mismo historial lógico. |
| QA-006 | P0 | Hecha (CI verde; navegador pendiente QA-008) | QA-004, QA-005 | Replay versionado y hashes de estado; importar logs completos y detectar divergencia exacta. Los logs truncados se identifican como parciales. |
| QA-007 | P1 | Hecha (CI verde) | QA-003 | Pruebas generativas con invariantes y reducción automática de casos fallidos; semilla guardada. |
| QA-008 | P1 | Pendiente | QA-001 | Playwright real en CI: worker, errores, recarga, pausa, cancelación, UI y sesiones; pruebas de la sección 5. |
| QA-009 | P1 | Pendiente | QA-004, QA-005 | Simulador headless de encuentros con motor real, despliegue y límites de seguridad; salida JSONL/CSV. |
| QA-010 | P1 | Pendiente | QA-009 | Bots de referencia independientes y matriz estratificada; versión anterior congelada, misma configuración y semillas. |
| QA-011 | P1 | Pendiente | QA-004, QA-005 | Fixtures tácticas por misión; evaluar acciones recomendadas/aceptables/prohibidas, no imponer una única jugada equivalente. |
| QA-012 | P1 | Pendiente | QA-009 | Detectores estratégicos y de bloqueo; pruebas positivas y negativas de cada detector. |
| QA-013 | P1 | Pendiente | QA-009, QA-010 | Simulador de campaña con bajas, reclutas, evolución y reservas reales; verificar alcanzabilidad y despliegues. |
| QA-014 | P1 | Pendiente | QA-006, QA-012 | Informes automáticos con replay, métricas y comparación pareada contra baseline. |
| QA-015 | P1 | Pendiente | QA-007 a QA-014 | CI escalonada (commit, PR, nocturna y semanal); artefactos descargables, fallos duros bloquean integración. |
| QA-016 | P2 | Pendiente | QA-014 | Perfilado de profundidad, coste de evaluación y cierres; optimización medida, sin pérdida de calidad. |
| QA-017 | P2 | Pendiente | QA-014 | Iterar heurísticas: rutas legales, amenazas, objetivos y coordinación; verificar regresiones y patrones. |
| QA-018 | P2 | Pendiente | QA-013, QA-014 | Ajustar CSV de costes, presupuestos, formaciones y perfiles, con datos de facción y composición; resolver diseño de cierre si procede. |
| QA-019 | P2 | Pendiente | — | Actualizar documentación normativa desfasada y enlaces a escenarios vigentes (AUD-10). |

**Siguiente tarea: QA-008.** La comprobación en navegador real se mantiene en QA-008. Las demás permanecen pendientes.

### Protocolo para abordar una tarea

1. Leer PROJECT_CONTEXT, CURRENT_WORK y contrato relevante; revisar main actual.
2. Reproducir el hallazgo en la baseline vigente; conservar un caso mínimo que falle antes del arreglo.
3. Aplicar cambio limitado a la tarea sin introducir ajustes de balance no solicitados.
4. Ejecutar tests existentes y nuevos; guardar comando, resultado, versión, semilla y artefactos.
5. Marcar estado (Pendiente / En curso / Bloqueada / Hecha), añadir enlace al commit y evidencia. Si no se puede reproducir, documentar por qué; no cerrar como corregido.
6. Cualquier decisión de reglas o umbrales aún no aprobada permanece propuesta. No borrar casos de regresión para hacer pasar el pipeline.

## 3. Plan de pruebas del motor

Mantener npm test (Node 22, node:test), ampliando los tests existentes sin duplicarlos.

| Área | Cobertura mínima |
|---|---|
| Movimiento | Cada pieza base/evolucionada, equipos y orientaciones; bordes/esquinas, aliados, enemigos, prisioneros, obstáculos, rebotes de alfil, salto de caballo, promoción y cambios de facing. |
| Combate | Captura vs destrucción, rescate al abandonar casilla, recapturas, prisioneros múltiples, escudo de torre y rechazos, intercambio real, cargas de evolución y su consumo. |
| Ciclo | Acciones legales/ilegales, turno perdido de ambos equipos, tablas, no actuar tras finalizar, orden de victoria/cierre, cierre de casilla ocupada/aviso, rondas exactas antes/en/después del límite. |
| Despliegue | Presupuesto exacto/excedido, coste cero rey misión, tres oleadas, compromiso, reservas, refund, falta de espacio, pieza superior a cuota, rival sin casilla, posibilidad de comenzar. |
| Campaña | Conservación de supervivientes y reserva, bajas definitivas, reclutas sin evolución prematura, pareja real, progresión de cuatro niveles, reset, derrota, migraciones de sesión, aislamiento de Pruebas de campaña. |
| Datos | CSV incompleto, filas duplicadas, perfiles inválidos, costes y presupuestos inviables, obstáculos superpuestos, IDs duplicados, traducciones ausentes. |

### Invariantes generativas

Generar estados alcanzables mediante secuencias legales y fixtures límite; usar estados malformados por separado para pruebas de rechazo. Verificar tras cada acción y restauración.

| ID | Invariante |
|---|---|
| INV-01 | Pieza físicamente activa dentro del tablero. |
| INV-02 | Máximo una pieza físicamente activa por casilla; prisioneros pueden coexistir según reglas. |
| INV-03 | Sin piezas activas ni prisioneros sobre obstáculos bloqueantes tras resolver cierre. |
| INV-04 | Destruidos no vuelven durante el encuentro. |
| INV-05 | Prisioneros no actúan. |
| INV-06 | Acción elegida pertenece al conjunto legal de ese estado. |
| INV-07 | Reserva no actúa ni cuenta para victoria. |
| INV-08 | Presupuestos, cuotas y compromisos se respetan. |
| INV-09 | Una acción completa consume un turno; skips no cuentan como acciones, pero skip enemigo cuenta ronda de supervivencia. |
| INV-10 | Búsqueda no muta estado original, ni con timeout o excepción. |
| INV-11 | No se modifica combate tras estado terminal. |
| INV-12 | Guardar/restaurar conserva estado lógico y próxima decisión determinista. |
| INV-13 | Mismos datos, semilla y presupuesto por nodos producen mismos resultados. |
| INV-14 | Motor y transición de IA exacta producen estados/resultados iguales; diferencias de proyección aproximada se miden y documentan. |
| INV-15 | Identificadores únicos y referencias válidas. |
| INV-16 | Cierre preserva requisitos de conectividad/movilidad contractuales; aviso y semilla coherentes. |
| INV-17 | Cargas, estados de evolución y contadores no son negativos ni se consumen dos veces. |

Usar un generador reproducible (p. ej. fast-check o generador propio), reducción de contraejemplos, casos pequeños exhaustivos y comparación de Minimax podado/no podado en posiciones reducidas. Probar orden de roster, simetrías solo donde las reglas permitan, clonación y reversibilidad de probes.

## 4. Pruebas de calidad de IA

Fixtures versionadas con nivel/reglas, turno, unidades y habilidades, obstáculos, aviso, contadores, perfil y presupuesto, semilla, acciones aceptables y criterio de evaluación independiente. Las victorias/derrotas inmediatas se verifican enumerando acciones legales y respuestas, no usando exclusivamente la misma heurística bajo prueba.

| ID | Posición | Esperado |
|---|---|---|
| AI-01 | Victoria inmediata | Ejecutarla. |
| AI-02 | Derrota evitable en un turno | Evitarla cuando exista respuesta segura. |
| AI-03 | Captura seguida de recaptura desfavorable | Evaluar intercambio completo. |
| AI-04 | Prisionero aliado rescatable | Valorar rescate si aporta al objetivo. |
| AI-05 | Capturar vs destruir | Adaptarse a objetivo y posibilidad de rescate. |
| AI-06 | Rey defensor amenazado | Proteger objetivo. |
| AI-07 | Rey seguro | Evitar desplazamiento inútil. |
| AI-08 | Aviso de cierre | Evitar pérdidas innecesarias. |
| AI-09 | Objetivo detrás de muro | Buscar ruta alcanzable. |
| AI-10 | Sacrificio que gana | Aceptarlo. |
| AI-11 | Sacrificio sin beneficio | Rechazarlo. |
| AI-12 | Torre con escudo | Prever rechazo. |
| AI-13 | Promoción accesible | Valorar evolución. |
| AI-14 | Intercambio real decisivo | Usarlo. |
| AI-15 | Rival inmovilizado | Anticipar skip. |
| AI-16 | Ambos inmovilizados | Reconocer tablas salvo prioridad terminal. |
| AI-17 | Persecución cíclica | Romper ciclo cuando haya alternativa útil. |
| AI-18 | Victoria por cierre | Medir coherencia con diseño, no declararla ilegal. |
| AI-19 | Presupuesto agotado | Acción legal o resultado terminal correcto. |
| AI-20 | Permutación del roster | Sin sesgo sistemático; permitir empates equivalentes. |
| AI-21 | Última ronda supervivencia | Prioridad terminal correcta, incluso ataque rechazado o skip. |
| AI-22 | Rey ordinario del jugador perdido en captura | Partida continúa si quedan unidades. |

### Objetivos específicos

- **Destrucción:** intercambios favorables, presión coordinada, rescates, piezas infrautilizadas. Eliminar toda la banda activa rival.
- **Escolta:** interceptar rey especial, bloquear rutas legales hacia fila objetivo, anticipar rutas alternativas y priorizarlo frente a piezas secundarias. Verificar muerte del rey y eliminación del rival.
- **Captura:** objetivo asimétrico; proteger rey enemigo y responder a amenazas múltiples sin pasividad. El rey atacante no es objetivo terminal.
- **Supervivencia:** eliminar todas las piezas activas del jugador antes de 20 rondas (leer CSV en runtime), priorizar último superviviente, persecución y sacrificios útiles, presión creciente; no confundir rey ordinario con rey de misión. Medir victorias por cierre separadamente.

## 5. Integración y navegador

Propuesta: Playwright con servidor estático, Chromium en PR y ampliar a Firefox/WebKit y viewport móvil en ejecución programada. Capturar pageerror, errores de consola/red no esperados, traces y screenshots en fallo.

| ID | Flujo |
|---|---|
| E2E-01 | Menú, selección de las tres facciones, carga de recursos, bienvenida de misión. |
| E2E-02 | Despliegue real de tres oleadas, reserva y puntos. |
| E2E-03 | Worker real recibe solicitud, emite progreso y resultado, aplica una acción exactamente una vez sin excepción. |
| E2E-04 | Reinicio, salida, cambio de nivel y pausa durante búsqueda y durante retardo/animación; sin respuesta antigua ni modificación mientras pausado (definir contrato). |
| E2E-05 | Recarga en cada fase; restauración de contador, aviso, evolución y turno. |
| E2E-06 | Victoria, derrota, tablas, turno perdido, reintento automático por cierre, avance de campaña. |
| E2E-07 | Captura/destrucción/cancelación, doble click, input durante animación. |
| E2E-08 | UI móvil/escritorio, proyección de casillas, navegación de cuaderno, reduced motion. |
| E2E-09 | Localización ES/EN, sin claves visibles, textos de misión coherentes con datos. |
| E2E-10 | Almacenamiento corrupto, versiones antiguas, cuota agotada; recuperación sin corrupción. |
| E2E-11 | Fallos de worker: no responde, lanza error, mensaje inválido, resultado tardío o duplicado; watchdog y fallback con recuperación acotada. |
| E2E-12 | Modo Pruebas de campaña y exportación JSON; no tocar progresión ni sesión normal. |

## 6. Simulador autónomo y reproducible

Entrada: commit y versión de esquema, hash de CSV/perfiles, nivel, facciones, roster, despliegue, semillas separadas, estrategia por equipo, presupuesto por nodos o tiempo, límites de acciones y política de cierre. Despliegue automático usando API real → agente jugador / IA real → motor común → invariantes y telemetría por transición → resultado y replay. Sin DOM, música, animaciones ni retardos. No usar la evaluación enemiga sin adaptación para jugador: las misiones son asimétricas.

- Headless rápido para calidad, modo determinista por nodos y modo separado de rendimiento con tiempo real.
- Límite de acciones/tiempo para evitar simulaciones infinitas; clasificar como timeout/anomalía de simulación, no inventar resultado de partida.
- Parallel workers de Node con concurrencia limitada; preservar orden canónico de informes y semillas.
- Replay con estado inicial y configuración completa, acciones elegidas, semilla y hash tras cada transición. No volver a elegir acciones para reproducir un log. Modo adicional verifica que el agente elige igual.
- Exportar fixtures mínimas a tests/regression. Logs de navegador incompletos no deben prometer replay íntegro.

### Agentes de referencia

| Bot | Estrategia |
|---|---|
| Aleatorio | Acción legal uniforme, semilla fija. |
| Materialista | Intercambios inmediatos. |
| Agresivo | Ataques y acercamiento. |
| Defensivo | Seguridad y conservación. |
| Especialista | Objetivo propio de misión. |
| Evasivo | Huida y supervivencia. |
| Explotador | Bloqueos, ciclos y ventajas del cierre. |
| Referencia | Versión estable anterior, congelada con configuración. |

No limitarse a self-play; dos agentes iguales pueden ocultar los mismos errores.

### Matriz de simulaciones propuesta

4 niveles × 3 facciones × 8 estrategias × 3 composiciones × 10 semillas = 2.880 encuentros iniciales. Escalar por presupuesto de cómputo y medir primero un piloto. Incluir presets y rosters alcanzables (banda equilibrada, escasa, evolucionada, muchos peones, etc.), despliegues alternativos, obstáculos y cierre, variaciones controladas de presupuesto y perfiles. Comparar versión A/B con mismos escenarios y semillas; no intercambiar lados sin adaptar objetivos. Separar datos de ajuste y validación.

Campañas completas independientes: iniciar con banda real de cada facción; llevar bajas, reclutas, reservas y evolución de un nivel al siguiente; medir deserción por derrota, presupuesto inutilizado, imposibilidad de despliegue y tasa de completar campaña. No regenerar artificialmente el roster. No cambiar balance hasta contar con baseline.

## 7. Detectores y telemetría estratégica

| ID | Patrón | Señal inicial (calibrable) |
|---|---|---|
| PAT-01 | Pendular | A-B-A-B de una pieza, tres o más oscilaciones sin beneficio. |
| PAT-02 | Bucle | Repetición de hash de posición táctica con mismo turno; registrar por separado contadores/semilla que pueden seguir avanzando. |
| PAT-03 | Pasividad | Ventana de 6 turnos propios sin progreso objetivo, amenaza útil, rescate ni mejora defensiva. |
| PAT-04 | Obsesión | Concentración anómala de acciones en una pieza teniendo alternativas útiles. |
| PAT-05 | Rey errante | Movimiento de rey seguro sin beneficio objetivo o posicional medible. |
| PAT-06 | Suicidio | Pérdida evitable sin compensación según respuesta legal y objetivo. |
| PAT-07 | Miopía | Victoria inmediata omitida o derrota inmediata evitable. |
| PAT-08 | Persecución ciega | Distancia geométrica baja, coste de ruta legal no mejora; incluir objetivo inalcanzable. |
| PAT-09 | Infrautilización | Pieza con oportunidades legales repetidas nunca utilizada. |
| PAT-10 | Abuso del cierre | Proporción y circunstancias de victorias por cierre elevadas respecto a baseline/objetivo. |
| PAT-11 | Fallback | Frecuencia por perfil, nivel, dispositivo, error y timeout. |
| PAT-12 | Sesgo | Resultados desproporcionados por posición, facción, roster u orden interno. |
| PAT-13 | Regresión | Caída pareada frente a versión estable en eficacia objetiva o nuevas anomalías. |
| PAT-14 | Bloqueo | Estado sin turno resoluble, sin progreso tras respuesta inválida, o exceso de acciones. |

No tratar alertas heurísticas como bugs confirmados. Validar cada detector con ejemplos positivos y negativos; incluir excepciones justificadas (huir de amenazas, defender, sacrificar para victoria). Comparar por misión y fase; mostrar denominador, número de casos y distribución/intervalos de incertidumbre. No exigir paridad de win rate en misiones asimétricas.

Registrar: resultado y razón, nivel/perfil/facción/roster, turnos y rondas, acciones por pieza/tipo, capturas, destrucciones, rescates, bajas, evolución, distancia legal al objetivo, movilidad, amenazas, cierres, profundidad solicitada/real, nodos, latencia, timeouts, fallback, errores JS, estado anterior/posterior y opciones/evaluación en incidentes. Evitar identidad de usuarios; logs locales de navegador siguen separados de simulación.

### Criterios iniciales

Son objetivos propuestos, no resultados medidos. Ajustar los de rendimiento y estrategia después del piloto.

| Métrica | Objetivo inicial |
|---|---|
| Acciones ilegales, excepciones JS, bloqueos, divergencias de transición exacta | 0 |
| Replay determinista íntegro reproducible | 100% |
| Victoria inmediata aprovechada / derrota inmediata evitable en fixtures exactas | 100% |
| Errores de comunicación worker en condiciones normales | 0 |
| Acciones de emergencia en condiciones normales | <1% |
| Victoria contra bot aleatorio en escenarios equilibrados | >80%, exploratorio, no umbral universal |
| Profundidad real, latencia p50/p95/p99, nodos, timeout | Establecer baseline por nivel y hardware; después fijar límites. |
| Patrones y win rates | Comparación con baseline por misión, perfil y composición; alerta, no fallo automático sin criterio validado. |

### Informe de fallo

Ejemplo ficticio: PAT-01, escolta, semilla 48192, acción inicial 12, cuatro repeticiones: una torre alterna casillas sin mejorar ruta legal al rey. Adjuntar identificador, severidad, estado inicial y final, acciones con coordenadas, hashes, configuración, evaluación/desglose, resultado, versión/commit, replay y comando exacto; distinguir observación, hipótesis y causa confirmada. Exportar JSONL por partida, CSV agregado e informe Markdown/HTML; permitir filtrar por nivel, facción, bot y patrón.

## 8. Estructura y ejecución propuestas (no implementadas)

```text
src/core/TurnEngine.js
tests/
  unit/
  integration/
  invariants/
  ai-scenarios/
  regression/
  e2e/
testing/
  MatchSimulator.js
  CampaignSimulator.js
  SeededRandom.js
  ReplayRunner.js
  PatternDetector.js
  ReportGenerator.js
  bots/
  fixtures/
reports/           # artefactos CI, no versionar partidas masivas
  matches.jsonl
  metrics.csv
  failures/
```

Conservar tests actuales y reorganizar solo si aporta valor. Usar engine puro sin referencias al DOM, inyectar configuración/azar/reloj y separar decisión, ejecución y presentación.

```bash
npm test                    # existente
npm run test:invariants     # propuesto
npm run test:ai
npm run test:e2e
npm run test:simulation
npm run test:campaign
npm run test:regression
npm run test:all
```

| Frecuencia | Suite |
|---|---|
| Cada push a main y PR | Tests unitarios, integración, invariantes acotadas, fixtures tácticas y regresión rápida. |
| PR y main | Smoke de navegador; CI bloquea fallos duros. |
| Nocturna | Simulación estratificada, detección de patrones y navegador ampliado. |
| Semanal | Campañas completas, balance, rendimiento. |
| Cambios IA/CSV | Comparación pareada con baseline estable; no mezclar varias modificaciones sin identificar efecto. |

CI existente: [.github/workflows/tests.yml](../.github/workflows/tests.yml). Añadir jobs progresivamente, con límites de ejecución y subida de artefactos aun en caso de fallo. Publicar métricas agregadas y fallos reproducibles; no versionar grandes volúmenes de trazas.

## 9. Secuencia estratégica

1. Estabilizar worker y manejo de acciones (QA-001/002/008).
2. Compartir transición, resolución de turnos y victoria (QA-003/004).
3. Determinismo, replay e invariantes (QA-005/006/007).
4. Simulación, agentes y campañas (QA-009/010/013).
5. Escenarios tácticos, detectores, informes y CI (QA-011/012/014/015).
6. Optimización y balance informado (QA-016/017/018). Actualizar contratos y documentación histórica (QA-019).

Antes de incorporar nuevas mecánicas, priorizar P0. El resultado deseado es convertir cualquier partida problemática en una regresión reproducible y medir objetivamente si cada cambio mejora la IA.

## 10. Registro de avances

| Fecha | Tarea | Cambio / evidencia |
|---|---|---|
| 2026-11-30 | Plan | Auditoría estática y backlog documentados. No se han ejecutado tests ni aplicado arreglos. |
| 2026-11-30 | QA-001 | Eliminado identificador sobrante y protegida recepción de mensajes duplicados durante el retardo. Reproducido ReferenceError ejecutando el método original con dobles de worker/reloj; método corregido pasa con y sin retardo, cancela watchdog y aplica resultado una vez. Nuevo tests/ai-worker-result.test.js ejecuta GameApp real con dobles; CI y navegador pendientes. |
| 2026-11-30 | QA-001 | [CI unitario](https://github.com/diegosdlc/Turn-Over/actions/runs/46507575584) y despliegue Pages completados con éxito; navegador real pendiente en QA-008. |
| 2026-11-30 | QA-002 | Reproducción del controlador anterior: null reentra en resolveTurn, unidad inexistente deja turno sin avanzar y coordenadas fuera del tablero se envían a moveUnit. Validación canónica al aplicar, fallback finito (progreso legal, emergencia, primera legal), manejo de mensajes malformados y worker aislado por petición. Tests nuevos: tests/ai-action-validation.test.js. [CI unitario](https://github.com/diegosdlc/Turn-Over/actions/runs/46518347733) completado con éxito en commit [3b555d5](https://github.com/diegosdlc/Turn-Over/commit/3b555d5a2d563948859dfeb1b9f739cc1b652a02); prueba de navegador en QA-008. Se alinea la comprobación de intercambio real con la capacidad efectiva. Ante una incoherencia interna excepcional sin movimiento alternativo ejecutable, se registra ai-no-executable-action y se cierra el encuentro en tablas para evitar un bucle; no se aplica a resultados inválidos normales del worker. |
| 2026-11-30 | QA-003 | Introducido src/core/TurnEngine.js para ejecutar una acción de combate en el estado recibido, sin DOM ni almacenamiento. GameApp y Minimax llaman a la misma transición, que conserva operaciones GameState y contabiliza acciones una vez. Tests de paridad live/clone para ambos equipos, capturas/destrucciones, rescate, escudo, intercambio, promoción, orientación, hooks locales y acciones inválidas. Se conserva el modelo previo de victoria/cierre/turnos en IA hasta QA-004. Los hooks de estado se conservan cuando están presentes; el worker sigue recibiendo datos sin hooks de UI. [CI unitario](https://github.com/diegosdlc/Turn-Over/actions/runs/46520119862) completado con éxito en commit [74e2734](https://github.com/diegosdlc/Turn-Over/commit/74e27347d8b1f73e249dc35b7949b5207632d126); navegador real pendiente en QA-008. |
| 2026-11-30 | QA-004 | TurnEngine centraliza objetivos, cierre antes del cambio de turno, skips, tablas y finalización. Minimax resuelve el cierre exacto en todos los plies con su semilla local; tablas puntúan 0. Se guarda el turno ya resuelto tras un skip. Pruebas live/search y de prioridades terminales en tests/turn-lifecycle.test.js. El presupuesto temporal se mantiene; el coste de cierres profundos se medirá en QA-016. [CI unitario](https://github.com/diegosdlc/Turn-Over/actions/runs/46521016405) completado con éxito en commit [15df016](https://github.com/diegosdlc/Turn-Over/commit/15df01677c4d1021ec18f4351fc2b178286642ff); navegador real pendiente en QA-008. |
| 2026-11-30 | QA-005 | Semilla maestra persistente, streams independientes (IA/bot/despliegue/arena), semilla de decisión por acción y equipo, búsqueda acotada por nodos sin dependencia del reloj, margen cero y desempate no aleatorio con randomness=0. El despliegue de producción mantiene CSV y orden de coordenadas; desempates por semilla son opcionales para pruebas. API de bots lista para QA-010. Regresión de historial multijugada y guardado, worker/directo, presupuesto y aislamiento de streams. [CI unitario](https://github.com/diegosdlc/Turn-Over/actions/runs/46521868886) completado con éxito en commit [b2c91dd](https://github.com/diegosdlc/Turn-Over/commit/b2c91dd707e8889f74e3d012d13c15369b54fa0d). La ejecución por tiempo de producción sigue dependiendo de la profundidad completada; navegador en QA-008. |
| 2026-11-30 | QA-006 | Replay v1 integrado en exportación JSON y CLI npm run replay; configuración/estado inicial, hashes por comando real de despliegue y combate/ciclo, comprobación de primer desvío, clasificación de legado/truncado/reanudado/versiones. Los hooks ejecutables no son importables; se conserva el límite de logs y el visor gráfico queda fuera. Tests de GameApp y motor compartido en tests/replay.test.js; [CI unitario](https://github.com/diegosdlc/Turn-Over/actions/runs/46529086475) completado con éxito en commit [745607b](https://github.com/diegosdlc/Turn-Over/commit/745607be3f407ce7cd8f15cc2f1a3d24da35bc75). Exportación en navegador real pendiente de QA-008. |
| 2026-11-30 | QA-007 | Generador propio reproducible, 32 estados sintéticos (4 misiones) y 12 despliegues/combates de campaña (4 niveles × 3 facciones), verificaciones INV-01–17, comparaciones de búsqueda, reducción acotada de secuencias y artefacto JSON con semilla/elecciones/estados. CI pendiente. |
| 2026-11-30 | QA-007 | Primera [CI roja](https://github.com/diegosdlc/Turn-Over/actions/runs/46530823852) encontró INV-02 en supervivencia, semilla 303: capturas sucesivas acumulan dos prisioneros aliados; liberar ambos al salir provoca dos piezas activas en una casilla. Caso reducido de 13 elecciones conservado como regresión. Corrección: liberar un único aliado por salida, en orden de roster, conservando el resto congelado; mismo helper para escudo. Reglas de rescate múltiple no estaban especificadas; esta política evita pérdida o teletransporte. Versión de replay incrementada por cambio de semántica. [CI de revalidación](https://github.com/diegosdlc/Turn-Over/actions/runs/46531177243) completada con éxito en commit [2a688e6](https://github.com/diegosdlc/Turn-Over/commit/2a688e65546df37c79379eb1bbbb133e35a4de23). Navegador pendiente en QA-008. |
