# Directrices de diseño

- Definir la fantasía del jugador y los pilares antes de ampliar el alcance.
- Separar hipótesis, decisiones aprobadas y preguntas abiertas.
- Priorizar prototipos que validen la experiencia; documentar resultados y actualizar el GDD.
- No imponer mecánicas, plataformas, motores o estilos por defecto.
- Mantener la documentación del juego en su repositorio, con la revisión de origen de cada plantilla.
- Vincular decisiones con requisitos de OpenSpec mediante identificadores o enlaces relativos.

## Documentación visual

Guardar recursos junto a los documentos, por ejemplo:

```text
design-docs/
├── GDD.md
├── ArtBible.md
└── assets/
    ├── art/
    ├── characters/
    ├── maps/
    └── ui/
```

Markdown: `![Descripción](assets/characters/dragon.png)`.

HTML compatible con GitHub para ajustar tamaño: `<img src="assets/characters/dragon.png" width="300" alt="Diseño de dragón">`.

Usar texto alternativo descriptivo, nombres estables y rutas relativas. Optimizar imágenes y registrar autoría, procedencia y derechos de uso. No enlazar recursos no disponibles; distinguir referencias, bocetos y arte aprobado.
