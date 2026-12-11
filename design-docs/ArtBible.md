# Art Bible — Turn Over

- Estado: Borrador de documentación del juego existente; decisiones nuevas pendientes de aprobación.
- Versión: 0.1
- Plantilla de origen: [Game Design Toolkit @ 53c38e8](https://github.com/diegosdlc/game-design-toolkit/tree/53c38e88dfa88249a5a028c9f482478010195c58)
- Baseline: [Turn Over @ f35cf97](https://github.com/diegosdlc/Turn-Over/tree/f35cf972292074aae1a9124a1fab537c1d6e18dc)
- Revisión: 2026-12-11

## 1. Identidad y dirección artística
Partida casera de tablero, collage artesanal, papel, lápiz y cuaderno. La identidad debe favorecer la claridad táctica.
## 2. Lenguaje visual
Tablero 2D con proyección isométrica, piezas reconocibles por tipo y orientación, objetos bloqueantes diferenciados de prisioneros. Mantener concordancia entre arte y hitboxes.
## 3. Color y tipografía

| Uso | Color / fuente | Justificación |
| --- | --- | --- |
| Facciones | Verde, roja, amarilla | Identidad de origen, independiente del equipo |
| Título (propuesta) | Papel cálido, negro carbón y rojo lápiz | Giro y cambio de turno |
| Tipografía | Manuscrita/impresa de cuaderno; fuentes finales pendientes | Estética artesanal y legibilidad |

## 4. Personajes y criaturas
Rey, reina, peón, alfil, torre, caballo; versiones evolucionadas; arte por facción, tipo y vista north/south. El peón verde tiene sprites WebP de cristal turquesa; otros recursos finales pendientes. Conservar fallback visual.
## 5. Entornos y objetos
Mesa, tablero, obstáculos, muros del cierre y marcadores de destino de escolta. Evitar confundir casillas bloqueadas con ocupadas.
## 6. Interfaz
Cuaderno de cuatro pestañas, post-its, controles compactos de pausa/mute, menús y feedback contextual. No recortar tablero ni controles en móvil. Evitar rótulos incrustados no localizables en arte nuevo.
## 7. Animación y efectos
Elevación de selección, desplazamiento proyectado, brillo de despliegue, cadenas de captura, espadas de destrucción y aviso/muro de cierre. Animaciones visuales, sin alterar estado; respetar reducción de movimiento. Transición compartida del cuaderno pendiente.
## 8. Audio y música
Música existente en assets, volumen y mute. Identidad de instrumentos y biblioteca definitiva de efectos pendientes.
## 9. Producción de assets

| Tipo | Formato / resolución | Convención de nombres | Restricciones |
| --- | --- | --- | --- |
| Piezas | WebP/recursos existentes; resolución final pendiente | Facción/tipo/orientación | Transparencia, anclaje y escala coherentes |
| Tablero/UI | Recursos existentes; tamaños finales pendientes | Rutas estables | Legibilidad y adaptación táctil |
| Audio | Inventario existente; formatos Godot por verificar | Nombres estables | Validar bucles y desbloqueo en web |

Los assets de ejecución actuales permanecen en [assets/](../assets/). Referencias de diseño nuevas en [design-docs/assets/](assets/README.md).
## 10. Referencias y derechos
Inventario de autoría, licencias, fuentes y permisos pendiente; no se presupone que todo asset sea redistribuible.
## 11. Decisiones y ejemplos
Propuesta de título (pendiente de aprobación): letras de lápiz/tinta en papeles rasgados, flecha roja, alusiones discretas a ajedrez/mapa/dado, cinta, grafito y papel envejecido. Simplificar adornos y preparar silueta transparente para pantallas pequeñas. No implica sustituir arte actual.
