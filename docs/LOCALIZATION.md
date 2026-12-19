# Localización de Turn Over

La fuente de verdad de los textos es `locales/texts.csv`. Las columnas son `key,description,es,en,context` (UTF-8, comillas CSV estándar). El juego carga directamente este CSV una sola vez al iniciar, sin generar archivos JSON.

La columna `description`, situada inmediatamente después de `key`, explica en una frase dónde aparece cada texto dentro del juego. Se utiliza para contextualizar la traducción y no aparece en la interfaz. La columna `context` conserva la categoría general.

## Edición y nuevos idiomas

1. Edita el CSV con un editor de texto, Excel o Google Sheets. Conserva intacta cada `key` y los parámetros con llaves (`{name}`, `{points}`, etc.).
2. La interfaz usa `t('clave')`. Para parámetros usa `t('clave', { name: 'Ana' })`.
3. Para añadir otro idioma, incorpora una columna al CSV y amplía la lista `LANGUAGES`, el análisis de columnas de `src/i18n/index.js` y el selector en `index.html` y `src/level-ui.js`.
4. Los textos sin traducción a inglés vuelven al español. Si no existe la clave, se muestra la clave para detectar el error.
5. Ejecuta `npm test` para comprobar la consistencia del catálogo y las pruebas de reglas.

## Género del jugador

`setGender('masculine' | 'feminine' | 'neutral')` guarda la elección. Para frases que cambian según el género, define tres filas, como `player.greeting.masculine`, `player.greeting.feminine` y `player.greeting.neutral`, y usa `playerText('player.greeting')`. La variante neutra no requiere terminaciones no estándar.

El idioma y el género se guardan en `localStorage` de manera independiente del progreso y la sesión, y no afectan a las reglas de las partidas.

## UI

- HTML fijo: `data-i18n="clave"` y `data-i18n-aria="clave"`.
- HTML de cuaderno: claves `notebook.*`, cuyo contenido contiene HTML controlado por el proyecto.
- Texto dinámico del juego: llamada a `t()` en el momento del renderizado.
- Nombres de piezas: `pieceName()`, o `i18nNameKey` para piezas especiales de los laboratorios.
- La selección de idioma y género se puede cambiar desde Ajustes, el cuaderno o el inicio de una nueva partida (género).

**Nota visual:** las imágenes originales del menú incorporan rotulación española; en inglés se sustituyen visualmente por rótulos HTML traducidos. Para una solución gráfica definitiva, conviene generar los botones sin texto incrustado.

## Manual ilustrado de Godot

Las claves `manual.*` de `locales/texts.csv` corresponden a bloques completos, incluidas la cita, las anotaciones a lápiz y el índice. Conserva los pares de etiquetas `[b]…[/b]` para el énfasis. Las tarjetas de ejemplo comparten las claves `budget.*` y la composición de las tarjetas de la mesa. Las cifras ilustran una misión de ejemplo y no dependen de la partida.

El libro combina hojas de `game/manual/` sin texto traducible con bloques de `game/render/manual_page.gd`. El logotipo es parte del arte. Cada caja se mide en coordenadas de una hoja de 520 × 840 y se dibuja al doble de resolución. El papel de la primera hoja izquierda queda vacío. La portada con índice va a la derecha y el siguiente pliego presenta Misiones y Fase de Despliegue. Las reglas de consulta anteriores siguen a continuación.

Tras editar el catálogo, ejecuta `python3 scripts/stage-godot-content.py`, importa el proyecto con Godot 4.8 y ejecuta `godot --headless --path game --script res://tests/table_lab_smoke.gd`. La prueba recorre los pliegos en ambos idiomas y comprueba que cada bloque cabe en su caja.

Las fuentes variables Alegreya, Baskervville Italic, Caveat y Cinzel proceden de [Google Fonts](https://github.com/google/fonts/tree/main/ofl). Cada familia conserva su licencia SIL OFL en su directorio.
