# Catálogo de campaña

## Requisitos
### R1 — Acoplamiento por datos
La campaña MUST construir cualquier cantidad positiva de niveles válidos mediante los CSV canónicos. Un nivel nuevo MUST poder incorporarse añadiendo sus filas y cambiando el enlace del predecesor, sin cambios en motor, IA o controlador.
- **Dado** un quinto nivel con formación, preset y objetivo válidos, **cuando** se enlaza al antiguo final, **entonces** aparece en el selector y puede jugarse por el motor real.

### R2 — Progresión validada
La campaña MUST inferir raíz, orden y final de los enlaces, independientemente del orden de las filas. MUST rechazar IDs duplicados, destinos inexistentes o de laboratorio, varios predecesores, raíces múltiples, ciclos e islas.
- **Dado** un CSV reordenado, **cuando** se carga, **entonces** el orden de progresión no cambia.
- **Dado** un catálogo con enlace inválido, **cuando** se intenta cargar, **entonces** se rechaza con un error explícito.

### R3 — Continuidad
Un guardado MUST seguir identificado por el ID estable del encuentro. Al restaurar una partida válida MUST conservar el estado del combate y resolver el próximo nivel con el catálogo vigente.
- **Dado** un guardado con victoria en el antiguo final, **cuando** se añade un sucesor y se reanuda, **entonces** se ofrece continuar y se hereda la banda según las reglas existentes.

### R4 — Datos y QA
Los niveles y sus textos MUST mantener un único origen editable. La prueba sintética MUST conservar la separación del guardado de campaña. Un nivel sin texto de bienvenida propio MUST mostrar su objetivo genérico.
