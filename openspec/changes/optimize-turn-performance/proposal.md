# Fluidez del turno y tamaño de la banda

## Why

El cálculo del siguiente cierre bloquea la actualización de la moneda y reduce la profundidad que alcanza la IA. La banda heredada crece con las capturas y cada simulación copia también las piezas sin desplegar.

## What Changes

- Medir y reducir el trabajo por acción simulada preservando las reglas y la semilla.
- Limitar la banda entre niveles a diez piezas y ofrecer sustituciones al superar su capacidad.
- Reducir reconstrucciones de la mesa y controlar la carga de imágenes y sonido.
- Validar el recorrido previsto de 5 a 20 niveles. El modo infinito procedural queda como estudio futuro.

## Impact

Afecta a reglas, IA, transición de campaña, guardado, mesa 3D y pruebas web. Se mantienen los identificadores de nivel, los presupuestos de despliegue y el aislamiento del editor. La implementación está pendiente.

[Ruta y mediciones](../../../docs/OPTIMIZATION.md) · [Diseño](design.md) · [Rendimiento](specs/turn-performance/spec.md) · [Banda](specs/campaign-roster/spec.md) · [Tareas](tasks.md)
