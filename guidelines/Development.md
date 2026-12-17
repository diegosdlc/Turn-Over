# Directrices de desarrollo

## Norma general: SDD con OpenSpec

Todos los nuevos proyectos GitHub deben adoptar Specification-Driven Development mediante [OpenSpec](https://github.com/Fission-AI/OpenSpec), incluidos los videojuegos.

### Inicialización

Con Node.js compatible instalado, ejecutar desde la raíz del proyecto:

```sh
npm install -g @fission-ai/openspec@latest
openspec init
```

Seleccionar las integraciones de asistentes pertinentes y versionar los artefactos generados. Consultar la documentación oficial para requisitos y opciones de la versión instalada.

### Flujo de trabajo

1. Definir el objetivo, el alcance y las capacidades afectadas.
2. Crear un cambio OpenSpec con propuesta, requisitos y escenarios, diseño técnico y tareas, según el esquema del proyecto.
3. Revisar los artefactos y resolver dudas relevantes antes de implementar.
4. Implementar las tareas y mantener pruebas y documentación alineadas.
5. Validar las especificaciones y comprobar los criterios de aceptación.
6. Archivar el cambio completado y consolidar las especificaciones.

```sh
openspec validate <change-name> --strict
openspec archive <change-name>
```

No archivar cambios que no estén verificados. Los cambios de alcance se reflejan primero en los artefactos correspondientes.

## Política de ramas y pull requests de Turn Over

- Trabajar directamente sobre `main` por defecto. Los ajustes menores de interfaz, textos, animaciones, correcciones e iteraciones de funcionalidades existentes no requieren una PR nueva.
- Si existe una PR abierta solicitada por el propietario y el ajuste pertenece a su alcance, añadir el commit a esa misma rama. Si ya está mergeada, realizar el ajuste directamente en `main`.
- Crear ramas y PR nuevas únicamente por petición expresa del propietario. Mantener los commits acotados, OpenSpec y las validaciones pertinentes; SDD no exige abrir una PR por cambio.

## Relación con el GDD

El GDD es la referencia de intención, experiencia y reglas de diseño; OpenSpec define el comportamiento verificable del producto. El TDD recoge decisiones de arquitectura y restricciones. Mantener enlaces y evitar duplicar requisitos normativos.

## Repositorios de videojuegos

Copiar las plantillas necesarias desde el [Game Design Toolkit](https://github.com/diegosdlc/game-design-toolkit) y conservar su revisión de origen. Mantener código, pruebas, documentación y especificaciones versionados. Elegir el stack para cada proyecto según sus requisitos.
