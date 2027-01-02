# Tareas de implementación

## 1. Contrato y estado

- [ ] 1.1 Revisar valores iniciales de cargas/duración mediante playtesting; aplicar decisiones confirmadas: sobrevuelo total, colocación en casillas libres sin función, sin retroceso terminal y poderes exclusivos del jugador.
- [x] 1.2 Definir catálogo de poderes por ID de facción/bando y configuración de cargas/duración por encuentro; separar del origen de piezas y evolución.
- [x] 1.3 Integrar comandos gratuitos validados, estado y ciclo de vida en el motor; adaptar simulaciones sin duplicar la lógica de reglas.
- [x] 1.4 Definir esquema/migración de guardado de habilidades y checkpoints; probar reanudación, reinicios y datos viejos/corruptos.

## 2. Yg Gwol Tsung

- [x] 2.1 Adaptar trayectorias, rebote y simulación de IA al sobrevuelo de todo bloqueo intermedio (terreno y piezas), manteniendo legalidad de destino; impedir activación autónoma del rival.
- [x] 2.2 Gestionar activación, turnos propios, omisiones, expiración y reinicio; verificar que no cambia patrones ni destinos.
- [ ] 2.3 Probar obstáculos permanentes/destructibles y sobrevuelo de cierres definitivos sin aterrizar, destruir o reabrir esas casillas; verificar expiración, conectividad de la arena, piezas activas/prisioneros, peón, caballo y evoluciones.

## 3. Tolias Sol

- [x] 3.1 Implementar selección y validación de celda, ID de obstáculo estable y destrucción por reglas existentes.
- [x] 3.2 Implementar límites de uso por turno/encuentro, cancelación, protección de casillas con función y aviso de cierre; no restringir por conectividad y aplicar omisiones/tablas ordinarias cuando proceda.
- [ ] 3.3 Probar ocupación, prisioneros, neutrales, banderas, rutas objetivo, supervivencia, consumo de cargas y colocación sin avance de turno.

## 4. Kundora

- [x] 4.1 Capturar/promover/restaurar checkpoint lógico de turno propio; separar consumo de cargas y excluir historial de simulaciones.
- [x] 4.2 Invalidar IA, callbacks e interacción pendiente y resincronizar mesa, fichas, capturas, banderas y contador.
- [x] 4.3 Invalidar el retroceso desde cualquier resultado terminal (victoria, derrota o tablas), sin excepción antes de confirmarlo; prohibir retroceso interencuentro, de despliegue o encadenado hacia el pasado.
- [ ] 4.4 Probar primer turno, movimientos inválidos, salto de turno, derrota, capturas/destrucciones, escudos, evolución, neutrales, banderas, cierre/semilla, límites, reload y ausencia de duplicación de recompensas.

## 5. Presentación y pruebas

- [ ] 5.1 Crear los tres controles diegéticos junto al tablero: reloj de arena giratorio con cargas en ambas bases, reserva arrastrable de obstáculos mediante interacción de despliegue y token con alas/cargas/duración. Implementar alas y animación de levitación de las piezas activas de Yg Gwol Tsung y retirada al expirar; localizar y probar ratón/táctil, 16:9, 9:16, zoom, recarga y ausencia de solapes.
- [x] 5.2 Añadir escenarios de laboratorio y parámetros de editor, aislados de guardado de campaña; documentar cómo reproducir cada poder.
- [ ] 5.3 Ejecutar regresiones Godot (combate, IA, despliegue, objetivos, campaña, guardado, editor), paridad de reglas afectadas y smoke test de exportación web.
- [ ] 5.4 Medir tiempo de IA, memoria de snapshots y fluidez en combinación con cierres; contrastar balance por misión y ajustar parámetros tras playtesting.
- [ ] 5.5 Actualizar GDD/TDD, contratos de facciones, reglas, guardado y manual localizado; validar OpenSpec antes de archivar el cambio.

Multijugador, activación autónoma de habilidades por IA y modo infinito procedural quedan como decisiones futuras; no bloquean la primera entrega.

### Estado de la primera implementación

Motor, guardado v2, objetos 3D provisionales, manual ES/EN, editor y batería de pruebas implementados. Quedan playtesting de balance, validación visual y táctil en web/dispositivos reales, cobertura ampliada de casos límite, mediciones y archivado de OpenSpec.

- [x] 5.6 Incorporar interruptor global persistente en Ajustes (ES/EN); desactivar comandos, controles, vuelo e historial sin devolver cargas ni alterar obstáculos existentes. Respetar límites por encuentro y comprobar persistencia y simulación.
