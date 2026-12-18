# Diseño

- `balance/levels.csv` conserva el esquema existente: cada fila de campaña tiene `level_id` estable y `next_level_id` (vacío al final). No importa el orden físico de las filas.
- `game/core/campaign.gd` deriva una cadena conexa, con una única raíz, sin ciclos, referencias externas a campaña, múltiples predecesores ni niveles huérfanos. `campaign_content.gd` valida las tablas y publica `campaign_ids`, `is_campaign_level`, `next_campaign_level` y `build`. El selector, inicio, avance y guardado consultan ese catálogo; la IA y el combate consumen la misma definición que antes.
- En una partida guardada se conserva la definición y el estado del encuentro; solo el enlace de progresión se actualiza al cargar. La victoria en un antiguo nivel final permite avanzar si ese nivel ahora enlaza a otro.
- Las cartas de misión usan `deck.welcome.<id con guiones convertidos en guiones bajos>` si existe; si no, usan el texto genérico correspondiente al objetivo. Las cartas didácticas especiales del tutorial son contenido existente, no parte del mecanismo de progresión.
- Se adapta el lector JS heredado (oráculo de paridad, no aplicación publicada) y su fábrica genérica. La CI conserva pruebas específicas de los tutoriales y genera fixtures para los niveles de datos. No hay un segundo catálogo editable.
- Los niveles futuros se añaden con IDs nuevos, sin renombrar los existentes. La campaña sigue siendo lineal: las bifurcaciones requieren una futura ampliación del contrato. Los escenarios experimentales no se incorporan a la campaña hasta vincularlos y validar sus datos.
