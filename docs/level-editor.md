# Editor de niveles de Turn Over

Abre `/editor/` en la publicación de Godot. Durante la transición, la vista de la PR también se publica en `/preview/pr-<número>/workshop/editor/`. No necesita parámetros. El tablero usa A8 arriba a la izquierda, que corresponde a (0, 0) en los archivos.

1. Abre un ejemplo o copia una misión de campaña. **Nuevo** parte de una formación de destrucción editable. Asigna un ID libre, nombre y objetivo. El presupuesto se divide en tres rondas. Deja en blanco el inicio de las trampas para desactivarlas.
2. Elige pieza, facción, orientación y evolución. Toca una de las dos filas superiores para situar al rival. El rey empieza en el tablero y la IA despliega el resto por oleadas. Con **Mover**, toca la pieza y después una casilla libre. **Borrar** elimina también las marcas de la casilla.
3. Para **Escoltar neutral**, coloca un rey neutral en las filas 3 a 6 y toca cada casilla de su destino. Vuelve a tocar para quitarla. Si colocas varios, elige el rey protegido y edita los destinos individualmente. Los demás reyes también pueden huir de uno de los bandos.
4. Para **Capturar banderas**, coloca una o varias banderas y pinta las descargas del jugador (J) y del rival (R). Las dos zonas deben estar separadas y libres de obstáculos. Se pueden añadir reyes neutrales en la misma misión. Cambiar a otro objetivo elimina las banderas y descargas. Puedes deshacerlo.
5. Ajusta la IA, la banda de prueba y la carta inicial. **Probar nivel** arranca el mismo Godot de la publicación, con rival automático y una sesión aislada. **Reiniciar** repite el borrador y **Volver al editor** descarta la partida de prueba. En campaña se mantiene la banda acumulada.
6. **Exportar ZIP** guarda el diseño antes de cerrar o recargar la página. **Importar** abre el ZIP original o su `draft.json` de versión 1. Los cambios se mantienen en memoria y no se publican automáticamente.

## Integración en el repositorio

El ZIP contiene fragmentos para incorporar a las tablas existentes. Conserva sus cabeceras una sola vez. Añade las filas de `balance/levels.csv`, `enemy-formations.csv`, `obstacles.csv` y `player-presets.csv`. Combina la entrada por ID de `balance/level-mechanics.json`. Si hay carta, incorpora su fila en `locales/texts.csv` y traduce la columna inglesa. Elige el predecesor y ajusta los enlaces `next_level_id` para conservar una sola campaña conectada. El borrador tiene el sucesor vacío.

Los objetivos de escolta neutral y banderas usan una base de destrucción y la regla adicional en JSON. Un destino admite `{"kind":"reach","cells":[{"x":0,"y":0},{"x":1,"y":0}]}` y sigue admitiendo la forma antigua con x e y. Las zonas de descarga son listas independientes en `flagGoals.player` y `flagGoals.enemy`.

## Pruebas

Tras preparar el contenido de Godot, ejecuta `bash scripts/godot-strict.sh editor godot --headless --path game --script res://tests/editor_test.gd`. Para probar la web, ejecuta `python3 scripts/stage-editor.py RUTA_EXPORT_WEB` después de exportar Godot, sirve la carpeta por HTTP y ejecuta `EDITOR_URL=http://localhost:8000/editor/ node scripts/editor-smoke.mjs` con Playwright y Chromium instalados.

### Poder de facción

En las propiedades de la misión, elige la facción de prueba y abre **Poder de facción**. Permite desactivar su poder, variar sus cargas (0–10) y, para Yg Gwol Tsung, configurar cuántos turnos propios dura el vuelo (1–10). El ZIP conserva los ajustes por facción dentro de `mechanics.factionPowers`, por ejemplo `{"yellow":{"enabled":true,"charges":1,"duration":2}}`. Si no se indican parámetros, se usan los valores por defecto. El laboratorio de mecánicas también permite cambiar la facción con su selector, sin tocar las partidas guardadas de campaña.
