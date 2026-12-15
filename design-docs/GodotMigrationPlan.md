# Plan de migración — Turn Over a Godot

- Estado: iniciada en migration/godot; M0/M1 en curso, gates pendientes. See [baseline](../docs/GODOT_MIGRATION_BASELINE.md) and [spike](../game/README.md).
- Fecha: 2026-12-11.
- Baseline: [Turn Over @ f35cf97](https://github.com/diegosdlc/Turn-Over/tree/f35cf972292074aae1a9124a1fab537c1d6e18dc).
- Arquitectura de referencia: [Wyrmalist](https://github.com/diegosdlc/Wyrmalist), Godot 4.8 estable para Turn Over (Wyrmalist sirvió como referencia inicial con 4.5.1), GDScript, Compatibility, Web sin hilos.
- Requisito no negociable: navegador como plataforma oficial. GitHub Pages y previews por rama/PR. No introducir cambios de reglas o balance como parte del port.

## Estrategia

Migrar de forma incremental y diferencial en una rama de implementación independiente. Mantener main y su despliegue JS operativos hasta superar todos los gates. Conservar commit/tag de baseline y build JS recuperable. La rama debe incorporar cambios de main y revalidar fixtures si cambia la lógica; no congelar mejoras ajenas sin decisión del propietario.

## Fases y gates

| Fase | Entregables | Criterio de salida |
| --- | --- | --- |
| M0 — Baseline | Inventario de assets/contratos/URLs, resultados npm test, fixtures y replays completos, perfiles de carga/IA, capturas por viewport, guardados 6/7 anonimizados | Suite verde o defectos preexistentes registrados, baseline reproducible; QA-008 real o casos equivalentes para las rutas críticas |
| M1 — Spike | game/project.godot, escena 2D, ratón/toque, CSV real, audio tras gesto, persistencia, build Web monohilo, CI export y preview | Carga por HTTPS bajo subruta Pages; prueba real Chrome Android y Safari iOS, escritorio, recarga y ausencia de cabeceras COOP/COEP requeridas; si no pasa, no portar más |
| M2 — Core | GameState, reglas, TurnEngine, cierre, objetivos, evolución, campaña y datos | Igualdad de acciones legales y estados normalizados por comando en fixtures JS/GDScript; regresiones e invariantes existentes portadas |
| M3 — IA | Minimax, perfiles CSV, despliegue enemigo, cancelación, presupuesto y fallback | Misma decisión bajo modo determinista cuando hay equivalencia de algoritmo, orden y presupuesto; cualquier divergencia justificada; ningún bloqueo o acción inválida; métricas de frames y nodos |
| M4 — Presentación | Tablero, proyección/hitboxes, cuaderno, menús, sprites, HUD, animaciones, música, localización | Paridad funcional y visual revisada en los viewports base, interacción táctil y ratón, sin pérdida de controles; reduced motion y pausa |
| M5 — Persistencia y herramientas | Migración schema 6/7, claves legacy, campaña/opciones, replays y export JSON, URLs de pruebas, integración JS opcional | Importaciones y recargas idempotentes, sin pérdida de guardados ni mezcla preview/producción; export/import y replay comprobados |
| M6 — Release candidate | Export web final, Playwright, dispositivos físicos, documentación y comparación de rendimiento | Todos los requisitos OpenSpec y gates firmados; sin regresiones bloqueantes; QA pendiente relevante resuelta o aceptada explícitamente |
| M7 — Publicación | Merge autorizado, despliegue estable en URL actual, prueba de humo, rollback ensayado | Publicación verificada, datos preservados; conservar build legacy y commits para revertir |

## Arquitectura objetivo

```text
game/
  project.godot
  export_presets.cfg
  core/          # estado, reglas, transición, campaña, RNG
  ai/            # búsqueda cooperativa, despliegue y perfiles
  content/       # lectores CSV y niveles
  scenes/        # menú, encuentro, tablero, cuaderno
  systems/       # almacenamiento, audio, localización, logs
  platform/      # adaptadores web/nativos
  tests/         # headless, fixtures y replay
```

Durante el port, mantener src/, index.html, styles.css, tests/, balance/, locales/ y assets/ actuales. Los CSV y assets de raíz son la fuente única: preparar copia reproducible o staging de build hacia res://, no mantener dos catálogos editables. Incluir CSV sin transformar en export mediante filtro de archivos no recurso o modo Keep File cuando proceda; si se necesita conservar edición sin exportar de nuevo, evaluar carga de CSV estáticos externos por HTTP con fallback empaquetado. Validar rutas bajo /Turn-Over/ y /preview/. El layout final y retirada de archivos legacy son tareas posteriores al gate de publicación; no mover archivos en esta fase documental.

| Origen | Destino propuesto |
| --- | --- |
| src/core, GameState, TurnEngine | clases GDScript de lógica sin dependencia de Node/render |
| src/ai | servicio de búsqueda incremental y clonación de estado |
| src/content, balance/, locales/ | carga/validación de datos y traducciones |
| src/render, level-ui, CSS | Node2D, Control, señales, Tween/AnimationPlayer |
| src/systems | servicios de sesión, progresión, audio y logs |
| main.js | coordinador de fases/escenas, sin lógica de reglas |

## Compatibilidad y riesgos

- Web export monohilo, Compatibility/WebGL 2, sin depender de SharedArrayBuffer. Godot WASM añade descarga inicial y requisitos de GPU; detectar falta de soporte y ofrecer error claro y fallback legacy durante transición.
- IA JS actual usa worker y presupuesto de 4 s más watchdog. En web monohilo, un Minimax síncrono puede congelar la interfaz: diseñar iteración resumible por frame con cancelación y última profundidad completa, fallback legal y watchdog; benchmark antes de elegir alternativa. No reducir profundidad o cambiar heurísticas silenciosamente.
- Conservar aritmética uint32, orden de acciones, RNG (FNV-1a, Mulberry32, xorshift), JSON canónico, orden de arrays y hash de replay de 64 bits. Probar overflow, enteros, serialización y floats; versionar formatos si no se puede mantener compatibilidad exacta. Legacy verificable desde checkout original.
- Persistencia web: inspeccionar las claves reales y usar JavaScriptBridge para leer localStorage del mismo origen; migrar de forma atómica e idempotente, mantener copia original, validar datos, probar schema 6/7, progreso, ajustes y partida a medias. Si IndexedDB está deshabilitado, informar y ofrecer export manual. No importar automáticamente guardados de otras previews. Probar retorno a legacy sin pérdida; definir formato de intercambio o advertir límites de rollback antes de publicar.
- Preservar query params level, lab, faction y tutorial, nombres de rutas y aislamiento de playtests; mantener API/puente de integración solo si inventario confirma contrato existente; no imponer nueva dependencia UE.
- Safari/iOS, audio autoplay, foco/visibilidad, cambio de tamaño, notch, escalado táctil, pérdida de contexto WebGL y almacenamiento privado: probar comportamiento real. Android/iOS nativos son extensiones, no condición para dejar de soportar web; iOS requiere firma y Xcode.

## Criterios de paridad

**Lógica:** cuatro misiones, tres oleadas de presupuesto sin arrastre, seis CSV, orientación independiente, capturar/destruir, prisioneros apilados/rescate, obstáculos, todas las evoluciones, cierre con aviso y RNG, rey de misión y victoria asimétrica, supervivencia según CSV, paso/tabla/reinicio, campaña/reclutamiento/reserva, IA con reglas compartidas.

**UX:** menús, cuaderno Banda/Misión/Reglas/Ajustes, bienvenida/textos de misión y ES/EN/género, selección y controles contextuales, HUD, animaciones visuales, reducción de movimiento, volumen/mute/pausa, reanudación, pruebas de campaña y export logs. Pausa lógica completa y transición de cuaderno son pendientes del legado: registrar explícitamente alcance y no declarar paridad con funcionalidades inexistentes.

**Matriz web mínima propuesta:** Chrome/Edge y Firefox escritorio, Safari macOS, Chrome Android en teléfono/tablet, Safari iPhone/iPad. Versiones mínimas y dispositivos de referencia por fijar en M0. Verificar uso real de dispositivos Safari/iOS y Android; emulación Playwright no los sustituye. Probar tamaño pequeño, tablet, escritorio, cambio de viewport, orientación soportada, touch y ratón.

## Medición y criterio de rendimiento

Registrar hardware, navegador, commit, seed, perfil IA y datos. Comparar JS/Godot en carga fría/caliente, transferencia comprimida, memoria, p50/p95/p99 de frame, latencia de respuesta, tiempos de IA, nodos, profundidad, timeout y fallback. Propuesta inicial: p95 frame <= 33 ms durante juego/IA en dispositivo de referencia, ninguna congelación perceptible prolongada, respuesta de selección <= 100 ms p95, búsqueda dentro del presupuesto vigente (4 s más watchdog de 1 s, salvo ajuste aprobado). Carga inicial y memoria: establecer límites numéricos con M0/M1 antes de M2; no aprobar regresiones relevantes sin revisión. Son umbrales propuestos, no resultados medidos.

## CI, despliegue y rollback

- Mantener pipeline Node actual hasta publicar. Añadir import Godot headless, tests, export release Web con templates 4.8 fijadas, validación de artefactos, smoke browser y publicación de preview.
- Web export index.html y archivos asociados bajo subruta, HTTPS, MIME WASM y sin rutas absolutas erróneas. Mantener /preview/ y /preview/pr-<n>/, agregar preview por rama sin colisión; validar limpieza/actualización y producción intacta.
- Separar namespaces de guardado y cachés de previews. Evitar sobrescribir sesión activa del juego estable. Reusar patrón de Wyrmalist, no copiar workflows sin adaptar rutas, permisos y protección de ramas.
- Antes de activar Godot: registrar SHA/build legacy y estrategia de recuperación de guardados. Ensayar redeploy de legacy; si falla gate, revertir publicación, conservar diagnóstico y corregir en rama. La publicación y retirada del legado requieren aprobación explícita.

## Exclusiones
No rediseñar reglas, balance, narrativa ni arte final durante el port; no introducir multijugador, backend ni cuentas; no comprometer fecha o soporte nativo sin pruebas. Las mejoras de QA y diseño existentes siguen su backlog.

## Fuentes
[QA roadmap](../docs/QA_ROADMAP.md), [replay](../docs/REPLAY.md), [determinismo](../docs/DETERMINISM.md), [balance](../docs/BALANCE.md), [localización](../docs/LOCALIZATION.md), [Godot 4.8 export web](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_web.html), [JavaScriptBridge](https://docs.godotengine.org/en/4.8/classes/class_javascriptbridge.html), [FileAccess](https://docs.godotengine.org/en/4.8/classes/class_fileaccess.html).
