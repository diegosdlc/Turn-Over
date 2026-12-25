# Ruta de optimización de Turn Over

Plan del 26 de diciembre de 2026 para Godot 4.8 y la exportación web monohilo. Las reglas de campaña están decididas. Tanto su implementación como las optimizaciones siguen pendientes. [Diseño y tareas en OpenSpec](../openspec/changes/optimize-turn-performance/proposal.md).

## Alcance del juego

La campaña final tendrá **entre 5 y 20 niveles**. El objetivo es que el turno siga siendo fluido cuando empiecen los cierres de casillas y la banda esté completa. Los datos del catálogo se pueden seguir cargando al inicio mientras las mediciones lo permitan. El editor y los laboratorios deben seguir admitiendo escenarios individuales.

La **banda que pasa al siguiente nivel tendrá como máximo 10 piezas**. El límite cuenta a los supervivientes desplegados, las piezas que quedaron sin desplegar y las capturas que se incorporen. El presupuesto por oleada sigue decidiendo qué piezas pueden salir al tablero.

### Decisión después de la victoria

Primero se resuelven bajas, supervivencia, evolución y capturas según las reglas vigentes. Se excluyen el rey de misión, los neutrales, las banderas y las piezas destruidas. Si caben todos los reclutas, la transición continúa directamente. Si se supera el límite, el jugador compara las capturas disponibles y elige qué piezas conservar antes del siguiente despliegue. Ninguna pieza previa se elimina automáticamente.

| Supervivientes | Sin desplegar | Reclutas posibles | Resultado |
| ---: | ---: | ---: | --- |
| 6 | 2 | 2 | Pasan las diez piezas sin intervención. |
| 7 | 2 | 3 | Cabe un recluta sin bajas adicionales. El jugador elige cuál y puede sustituir piezas para aceptar más. |
| 6 | 4 | 2 | Se pueden mantener las diez actuales o sustituir una o dos por capturas. |

Se propone mostrar tipo, facción, evolución y coste de cada opción, permitir deshacer y confirmar una sola vez. Si se cierra el juego, la selección debe poder reanudarse. El entrenamiento conserva su reinicio de banda. El jugador solo gestiona sustituciones tras una victoria con un nivel siguiente. [Casos de aceptación](../openspec/changes/optimize-turn-performance/specs/campaign-roster/spec.md).

## Evidencia inicial

En [la revisión 9565b65](https://github.com/diegosdlc/Turn-Over/tree/9565b657a65b8f8e2e545c611b477b6b03471c2b), la búsqueda de la IA intenta ceder el control cada 4 ms. Una llamada a [la simulación del turno](../game/core/turn_engine.gd) puede tardar mucho más. Al anunciar una trampa, [la arena](../game/core/arena.gd) recorre las casillas libres y, para cada candidata admisible, copia el estado y comprueba conectividad y movilidad. La IA repite esa operación en cada rama que alcanza el aviso. El giro de la moneda depende de que el hilo principal vuelva a procesar fotogramas.

| Escenario | Sin aviso (ms) | Con aviso (ms) | Con aviso y prototipo local (ms) |
| --- | ---: | ---: | ---: |
| Entrenamiento | 0,28 | 74,4 | 2,8 |
| Destrucción | 0,59 | 117,9 | 6,9 |
| Escolta | 2,04 | 243,3 | 14,1 |
| Captura | 0,95 | 158,4 | 11,2 |
| Supervivencia | 1,34 | 160,2 | 11,0 |

Medición exploratoria sin renderizado ni audio. Se usó el despliegue de [la prueba de IA](../game/tests/ai_opponent_test.gd), facción verde, semilla 0 y turno enemigo. Se mantuvo la posición y se fijó el contador de acciones en 0 o en el inicio del cierre menos 2. Cada columna muestra el séptimo tiempo ordenado de 12 llamadas a `play` sobre copias independientes, rotando por las acciones legales. El tiempo excluye la copia inicial. El prototipo empleó máscaras de 64 bits y reutilizó movimientos cuya validez no dependía de la casilla cerrada. Es una referencia experimental local.

En Escolta, durante una búsqueda de cuatro segundos con aviso, el intervalo p95 entre actualizaciones pasó de 444 a 41 ms con el prototipo. A 60 FPS el fotograma completo dispone de 16,7 ms. Queda trabajo para repartir el cálculo y medir la fluidez real en navegador y tablet. En 51 simulaciones aisladas de Destrucción se mantuvieron estables la memoria estática y el recuento de objetos. La escena completa y sus recursos gráficos requieren una prueba aparte.

## Orden de trabajo

| Fase | Trabajo | Cómo comprobarlo |
| --- | --- | --- |
| 1. Cierres e IA | Registrar una referencia reproducible. Optimizar conectividad y movilidad, conservar el orden de candidatas y repartir las operaciones largas entre fotogramas. | Comparar advertencia, semilla, casilla cerrada, resultado y jugada elegida con presupuesto fijo de nodos. Medir también el turno real. |
| 2. Estado y banda | Separar los datos inmutables de las copias de simulación. Indexar ocupación y obstáculos. Implementar la decisión de reclutamiento y sacar las reservas inactivas de la búsqueda. | Verificar que la IA deja intacta la partida, que todas las acciones siguen siendo legales y que guardar, cargar y reiniciar conservan la selección. |
| 3. Mesa y controles | Actualizar solo obstáculos y miniaturas afectados. Reutilizar mallas y materiales compatibles. Evitar autoguardados por mera selección y limitar los diagnósticos web a las pruebas que los necesitan. | Medir selección, arrastre, captura, destrucción, cierre y giro de moneda. Comprobar colores, anillos, miniaturas y pruebas web. |
| 4. Libro, cartas y audio | Conservar las superficies reutilizables. Cargar ilustraciones por proximidad de lectura. Medir precarga de efectos, cambios de tema y capas de tensión con los recursos finales. | Alternar capítulos, mazos y niveles. Verificar memoria estable, textos localizados, continuidad musical y tamaño de descarga web. |

### Criterio de salida propuesto

Repetir en escritorio y Chrome en tablet Android con la misma versión, semilla, posición y dificultad. Comparar partidas cortas y recorridos de 20 niveles con banda completa, incluyendo neutrales, banderas y obstáculos destructibles. Separar carga inicial, primer fotograma de cada recurso y ejecución estable.

- Registrar p50, p95, p99 y máximo del intervalo entre fotogramas durante el giro, tiempo total de decisión, nodos y profundidad completada. En una pantalla de 60 Hz se propone alcanzar un p95 ≤ 16,7 ms y un p99 ≤ 33,3 ms en régimen estable. Son metas pendientes de validar en hardware.
- Medir memoria, objetos, nodos y recursos al volver al mismo menú tras ciclos de carga y reinicio. Investigar cualquier crecimiento sostenido después del calentamiento.
- Ejecutar las pruebas de reglas, campaña, editor, IA y navegador. Comparar determinismo por nodos y rendimiento por tiempo en pruebas separadas.

## Futuro · Modo infinito

Se estudiará un modo independiente con escenarios generados proceduralmente. El límite de 20 niveles corresponde a la campaña de autor. La propuesta es generar un encuentro cada vez, reutilizar la validación del editor y conservar la semilla, versión del generador, índice, banda y estado del encuentro activo. De esta forma se puede reanudar sin almacenar todos los tableros previos.

Antes de implementarlo habrá que definir dificultad, derrota y progresión de la banda. Probar semillas reproducibles, despliegues viables, objetivos accesibles y una salida segura si se agotan los intentos de generación. Medir memoria y tamaño de guardado en partidas largas. El generador queda fuera de las cuatro fases.
