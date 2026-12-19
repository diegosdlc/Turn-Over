# Arte 3D de Turn Over

Pipeline desde tablet: concepto → scripts Blender → commit en main (PR solo cuando se solicite) → CI → Godot y taller web.

- art/concepts/: referencias y licencias.
- art/scripts/build_models.py: generador de caballos de prueba (verde, rojo, amarillo) y peón verde.
- art/blender/overrides/: modelos manuales .blend; por ejemplo green_knight.blend. Tienen prioridad y no se sobrescriben.
- art/generated/: fuentes reproducibles .blend y versión de Blender (artefacto CI).
- game/assets/models/generated/: GLB importables, también en el artefacto CI.

Desde Actions descarga blender-model-sources y extrae el ZIP en la raíz del repo conservando los directorios. En PC con Blender instalado, ejecutar:
    blender --background --factory-startup --python-exit-code 1 --python art/scripts/build_models.py

El editor Android puede abrir Godot con GLB, sin instalar Blender. Si faltan los modelos, se muestran las escenas nativas existentes. El taller está en /Turn-Over/workshop/ y /Turn-Over/preview/pr-N/workshop/ cuando el build se publique. Utiliza model-viewer desde CDN, sin dependencia para el juego. Los diseños iniciales son prototipos, no dirección artística aprobada. El peón verde es un guardabosques con capucha ribeteada en dorado, túnica verde y crema, mochila y bastón solar, sin peana artística.

Contrato: Blender +Y frente, Z arriba; Godot -Z frente, Y arriba. Pivote en suelo; conservar zona de peana 0–0.12. Máximo 0.68 de ancho/profundidad, 1.08 de alto, 5.000 triángulos y 1 MiB por GLB. La peana de equipo y anillos de evolución/misión son responsabilidad de Godot. No incorporar reglas al recurso artístico. El resto de piezas conserva su escena original. Blender se instala del repositorio de Ubuntu 24.04 y se registra su versión exacta en cada artefacto; todavía no está fijada por hash.
