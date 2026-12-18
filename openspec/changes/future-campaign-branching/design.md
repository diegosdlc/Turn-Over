# Diseño propuesto — no implementar todavía

## Modelo de datos
Evolucionar la cadena definida por `next_level_id` hacia un grafo dirigido acíclico. Mantener `level_id` como identificador estable de la misión. Propuesta: una tabla canónica `balance/campaign-transitions.csv` con ID de transición, origen, destino, condición declarativa y clave de texto de elección. Los finales no tienen salidas. En la futura migración, convertir los enlaces existentes en transiciones incondicionales conservando su orden y evitar dos fuentes de verdad para la progresión.

## Gestor de campaña
Resolver las transiciones habilitadas al finalizar el encuentro empleando los resultados del motor y el contexto de campaña. Una ruta podrá depender de victoria, derrota, supervivientes, capturas, objetivos secundarios o decisiones anteriores. Presentar las alternativas disponibles cuando exista elección del jugador. La semántica exacta de derrota, combinación de condiciones, prioridad, rutas simultáneas y falta de rutas válidas requerirá una decisión explícita antes de implementar. No ejecutar código arbitrario procedente de CSV.

## Persistencia y compatibilidad
Registrar IDs estables de niveles y transiciones, historial de decisiones, recorrido y banda heredada. Mantener las reglas actuales de evolución y reclutamiento al ganar; definir qué ocurre al perder antes de habilitar una ruta por derrota. Resolver la continuación sin repetir ni contradecir una decisión ya confirmada. Migrar guardados lineales sin perder el estado del encuentro. Mantener el modo experimental separado del progreso normal.

## Validación
Verificar identificadores únicos, destinos y orígenes válidos, una raíz, alcanzabilidad estructural, ausencia de ciclos y condiciones reconocidas. Admitir convergencias y múltiples finales. Diferenciar conectividad estructural de alcanzabilidad real bajo condiciones, y detectar ambigüedades en los casos comprobables. El selector/editor deberá mostrar las relaciones sin depender del orden físico de las filas.

## Ejemplo conceptual
`nivel-1 → nivel-2 → {nivel-3a, nivel-3b} → nivel-4 → {final-a, final-b}`.

Este diseño es orientativo: no cambia el contrato lineal vigente ni compromete fechas.
