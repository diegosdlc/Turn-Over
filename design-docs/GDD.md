# Game Design Document — Turn Over

| Campo | Valor |
| --- | --- |
| Estado | Borrador basado en el juego existente |
| Versión | 0.1 |
| Autoría | Games of Tag; revisión del propietario pendiente |
| Última revisión | 2026-12-26 |
| Plantilla de origen | [Game Design Toolkit @ 53c38e8](https://github.com/diegosdlc/game-design-toolkit/tree/53c38e88dfa88249a5a028c9f482478010195c58) |
| Baseline | [Turn Over @ f35cf97](https://github.com/diegosdlc/Turn-Over/tree/f35cf972292074aae1a9124a1fab537c1d6e18dc) |

## 1. Visión del juego

### 1.1. Concepto
Juego táctico de tablero por turnos inspirado en el ajedrez, con bandas persistentes, decisiones de captura o destrucción, evolución y misiones asimétricas.

### 1.2. Género y plataformas
Estrategia táctica 2D para un jugador contra IA. Navegador como plataforma oficial, con ratón y entrada táctil. Godot y las plataformas nativas son una propuesta de migración, no el estado actual.

### 1.3. Público objetivo
Hipótesis: jugadores interesados en puzles tácticos, estrategia por turnos y gestión de recursos. Segmentación y evidencia de audiencia pendientes.

### 1.4. Pilares de diseño
Propuesta derivada de las mecánicas actuales; pendiente de ratificación.

| Pilar | Experiencia que protege | Decisiones que favorece | Decisiones que evita |
| --- | --- | --- | --- |
| Táctica legible | Entender posibilidades y consecuencias | Reglas coherentes, acciones legales visibles | Excepciones ocultas o IA con reglas distintas |
| Cada pieza importa | Decisiones con consecuencias entre encuentros | Reservas, rescate, reclutamiento, evolución | Mejoras gratuitas o bajas irrelevantes |
| Adaptación bajo presión | Resolver objetivos diferentes en un espacio cambiante | Misiones asimétricas, presupuesto, cierre anunciado | Resolver todas las misiones con la misma estrategia |
| Partida artesanal | Sentir que se juega sobre una mesa física | Papel, lápiz, cuaderno y feedback diegético | Interfaz que oculte el tablero o dificulte el control |

### 1.5. Referencias y diferenciación
Ajedrez como vocabulario de movimiento, no como reglamento. Diferencias: despliegue, orientación independiente, prisioneros, evolución, campaña y cierre del tablero. Otras referencias pendientes.

## 2. Gameplay

### 2.1. Fantasía del jugador
Dirigir una banda y conservarla mediante decisiones tácticas.

### 2.2. Objetivos
La campaña final tendrá entre **5 y 20 niveles**. El catálogo actual incluye entrenamiento, destrucción, escolta, captura y supervivencia. Las condiciones de derrota y alternativas dependen del objetivo; véanse los contratos y CSV.

### 2.3. Core loop
Elegir banda y alineación → desplegar dentro del presupuesto → alternar acciones y reaccionar al rival y al cierre → resolver encuentro → resolver evoluciones y elegir la banda que continúa → siguiente misión.

### 2.4. Flujo de juego
Menú, selección de facción, explicación de misión, despliegue en tres oleadas, combate, resultado y progreso. Permitir reinicio y reanudación. Una acción completa consume un turno; pasar por falta de acciones no es una acción.

### 2.5. Progresión
Solo participantes supervivientes de una victoria evolucionan según sus reglas. Las piezas sin desplegar conservan su evolución, los reclutas no evolucionan al incorporarse y las bajas quedan fuera de la banda. El peón puede evolucionar al alcanzar el borde opuesto durante el combate. [Evolución](../docs/EVOLUTION.md).

**Decisión de diseño pendiente de implementación.** Entre niveles se conservan hasta diez piezas en total, incluidas las supervivientes, las que quedaron sin desplegar y los reclutas que se acepten. Si las capturas exceden las plazas libres, el jugador elige tras la victoria cuáles incorporar y qué piezas sustituir. El entrenamiento conserva su excepción. [Ejemplos y alcance](../docs/OPTIMIZATION.md) · [Requisitos de banda](../openspec/changes/optimize-turn-performance/specs/campaign-roster/spec.md).

### 2.6. Dificultad
Configuración por nivel en CSV: presupuesto, obstáculos, formación, profundidad, aleatoriedad y perfil de IA. La supervivencia tiene desventaja intencional. Curva y resultados de pruebas de jugadores pendientes.

## 3. Mecánicas y sistemas

### 3.1. Reglas generales
Una acción de combate por turno. Jugador e IA comparten generador y transición autoritativos. Si un lado carece de acciones legales pasa; si ambos carecen, tablas. El estado lógico no depende de la presentación.

### 3.2. Sistemas de juego

| Sistema | Propósito y funcionamiento | Feedback, límites, balance y trazabilidad |
| --- | --- | --- |
| Movimiento y combate | Movimiento derivado del ajedrez; elección capturar o destruir; prisioneros congelados, tránsito y rescate al abandonar casilla | Acciones legales y controles contextuales; obstáculos sólidos distintos de prisioneros; rescate de un prisionero por salida en orden estable. [Reglas base](../PROJECT_CONTEXT.md) |
| Despliegue | Seleccionar piezas de la banda con coste base/evolucionado; tres oleadas con un tercio del presupuesto y sin arrastre | Reserva inactiva y sin coste; recolocación y retirada; límites de filas y casillas. [Despliegue](../docs/DEPLOYMENT.md) |
| Cierre del tablero | Aviso previo y conversión de casilla en muro permanente, con destrucción de ocupantes al resolver | Aviso, animación y muro; preservar movilidad/conectividad y ruta de escolta según contrato; configuración por nivel. [Balance](../docs/BALANCE.md) |
| Campaña y evolución | Roster persistente, supervivientes, reservas, reclutas y habilidades evolucionadas | Progresión y costes; rey de misión no forma parte del roster. [Evolución](../docs/EVOLUTION.md) |
| Poderes de facción | Habilidad gratuita exclusiva del jugador: Kundora retrocede una ronda (2 cargas); Tolias Sol coloca obstáculos destructibles (3, uno por turno); Yg Gwol Tsung sobrevuela unidades y terreno (1 carga, 2 turnos propios). | Objetos diegéticos con cargas; respetar destino y objetivos; sin retroceso terminal. Balance configurable por encuentro. [OpenSpec](../openspec/changes/faction-power-ups/proposal.md) |
| IA | Rival Minimax con perfiles tácticos por misión, mismas reglas que el jugador | Presupuesto temporal, fallback legal, semilla y presupuesto por nodos para pruebas. [Determinismo](../docs/DETERMINISM.md) |

## 4. Mundo y ambientación

### 4.1. Ambientación
Presentación de partida casera sobre mesa, con identidad de bandas. Universo narrativo, época y trasfondo pendientes.
### 4.2. Estructura del mundo
Secuencia lineal de entrenamiento y cuatro misiones en tablero cuadriculado en la versión actual. No se ha definido exploración fuera del tablero.
### 4.3. Localizaciones
Tableros/escenarios de campaña y fixtures de desarrollo; ambientación específica pendiente.

## 5. Narrativa

### 5.1. Contexto narrativo
Pendiente: origen del conflicto y trasfondo de las facciones.
### 5.2. Historia y evolución
La campaña genera continuidad mediante bajas, reclutas y evolución; trama escrita pendiente.
### 5.3. Técnicas narrativas
Mensajes de misión, tutorial y cuaderno; textos externalizados en [locales/texts.csv](../locales/texts.csv).

## 6. Personajes y entidades

### 6.1. Clasificación
Bandas Verde (alfil), Roja (torre), Amarilla (caballo); cada banda inicial tiene rey, reina, peón y pieza especial. Equipo, facción de origen y orientación son independientes.

### 6.2. Fichas de entidades

| Entidad/familia | Función y capacidad distintiva |
| --- | --- |
| Peón / Peón+ | Movimiento según equipo; versión evolucionada en ambas direcciones verticales y cuatro diagonales de captura |
| Caballo / Caballo+ | Salto; versión evolucionada amplía zona de despliegue |
| Alfil / Alfil+ | Diagonales; versión evolucionada permite rebote en borde no esquinero |
| Torre / Torre+ | Líneas; versión evolucionada rechaza primer ataque |
| Rey y Reina / + | Pareja evolucionada puede intercambiar posiciones una vez por encuentro si ambos activos |
| Rey de misión | Solo escolta; predesplegado, bloqueado para despliegue, gratuito, no se recluta ni evoluciona |
| Prisioneros y obstáculos | Prisioneros inactivos rescatables; obstáculos bloquean ocupación y tránsito según regla |

Detalle: [Facciones](../docs/FACTIONS_AND_BANDS.md), [Evolución](../docs/EVOLUTION.md). Personalidades y arte final pendientes.

## 7. Diseño de contenido

### 7.1. Tipos de contenido
Encuentros de campaña, piezas, formaciones, obstáculos y escenarios de prueba.
### 7.2. Estructura y variedad
Objetivos, despliegue, IA y obstáculos definidos en CSV; identificadores estables.
### 7.3. Incorporación y tutoriales
Explicación contextual, pestañas Misión y Reglas, bienvenida y ayudas localizadas; comprobar cobertura en playtest.
### 7.4. Catálogo de contenido

| ID | Tipo | Nombre | Función | Estado |
| --- | --- | --- | --- | --- |
| tutorial-00 | Campaña | Entrenamiento | Aprender el despliegue y el combate | Implementado, sin arrastre de bajas ni reclutas |
| tutorial-01 | Campaña | Destrucción | Eliminar rival | Implementado; balance iterativo |
| tutorial-02 | Campaña | Escolta | Llevar rey de misión a fila objetivo | Implementado; balance iterativo |
| tutorial-03 | Campaña | Captura | Capturar o destruir rey rival; perder rey propio no termina misión | Implementado; balance iterativo |
| tutorial-04 | Campaña | Supervivencia | Sobrevivir rondas configuradas o eliminar rival | Implementado; balance iterativo |

[CSV de niveles](../balance/levels.csv) prevalece sobre valores históricos: actualmente 20 rondas en supervivencia, 24 puntos del jugador; el rival tiene 30 según baseline. [Pruebas de campaña](../docs/MECHANICS_LABS.md).

## 8. Interfaz y experiencia de usuario

### 8.1. Cámara y presentación
Tablero proyectado sobre mesa, composición 2D isométrica; alinear coordenadas lógicas, sprites y selección.
### 8.2. Controles e interacciones
Ratón o toque para seleccionar, desplegar, mover y resolver captura/destrucción. Validar pantallas pequeñas y orientación; mando pendiente.
### 8.3. Interfaz y navegación
Menú inicial, cuaderno Banda/Misión/Reglas/Ajustes, mute, pausa, HUD de supervivencia y controles contextuales. Pruebas de campaña desde ajustes, aisladas del progreso normal.
### 8.4. Accesibilidad, opciones y localización
ES/EN, elección de género, volumen/mute, reducción de movimiento. Objetivos adicionales de accesibilidad pendientes. [Localización](../docs/LOCALIZATION.md).
### 8.5. Guardado y continuidad
Guardar progreso y sesión separados; reanudar, reiniciar encuentro sin perder roster y no contaminar campaña desde pruebas. Pausa lógica completa pendiente.

## 9. Dirección artística

### 9.1. Identidad visual
Collage de papel, lápiz, materiales de mesa, piezas con vistas frente/espalda y marcadores legibles. [Art Bible](ArtBible.md).
### 9.2. Dirección sonora
Música de fondo, ajustes de volumen y mute; identidad sonora final y efectos pendientes.

## 10. Alcance

### 10.1. Prototipo, MVP y producto final

| Entrega | Incluye | Excluye | Criterio de éxito |
| --- | --- | --- | --- |
| Prototipo actual | Entrenamiento, cuatro misiones, IA, mesa 3D y CSV | Arte final completo | Reglas y flujo jugables; validación integral pendiente |
| MVP migrado (propuesto) | Paridad del prototipo y publicación web | Nuevas mecánicas o contenido por la migración | Gates de [migración](GodotMigrationPlan.md) |
| Campaña final | De 5 a 20 niveles, banda de hasta diez piezas | Modo infinito | Completar el recorrido con reclutamiento, sustituciones y reanudación |

**Exploración futura.** Se estudiará un modo infinito independiente con escenarios generados proceduralmente. Su progresión y sus condiciones de finalización quedan abiertas.

### 10.2. Restricciones y riesgos
Compatibilidad web obligatoria; carga WASM, IA monohilo, almacenamiento, tacto y paridad visual por validar. No ampliar alcance durante la migración.
### 10.3. Distribución y modelo de negocio
Web pública por GitHub Pages; distribución nativa y monetización pendientes.

## 11. Validación

### 11.1. Hipótesis y pruebas de juego

| ID | Hipótesis | Prueba | Criterio de éxito | Resultado |
| --- | --- | --- | --- | --- |
| V-001 | Objetivos exigen estrategias distintas | Playtests cuatro misiones | Diferencias observables en decisiones | Pendiente |
| V-002 | Despliegue y evolución crean elecciones relevantes | Simulación y campaña | Alineaciones viables y alternativas tácticas | Pendiente |
| V-003 | El cierre introduce presión legible | Playtest de avisos y derrotas | Jugador comprende el riesgo antes de resolver | Pendiente |
| V-004 | Godot conserva experiencia web | Comparación de baseline, replays y dispositivos | Gates de migración superados | Pendiente |

### 11.2. Resultados e iteración
[QA roadmap](../docs/QA_ROADMAP.md) conserva evidencia y pendientes. No se han ejecutado pruebas nuevas al elaborar este documento.

Documentos: [Pitch](GamePitch.md) · [Art Bible](ArtBible.md) · [TDD](TechnicalDesignDocument.md) · [OpenSpec](../openspec/).
