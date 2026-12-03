# K1.4-V3-R8 — Escalera real, planta progresiva y visión con memoria

Fecha: 2026-12-03
Base: `a55aadc` (K1.4-V3-R7)
Estado: **pendiente de validación visual del usuario**. No iniciar K1.5 antes de `OK V3`.

## Observaciones del usuario que originan R8

1. La escalera seguía pareciendo una baldosa plana apoyada en el suelo, no una escalera con peldaños y altura.
2. Al subir, la planta superior no aparecía de forma progresiva.
3. Se pedía un sistema de visión y memoria tipo Project Zomboid: solo se ve lo que el personaje mira, lo ya visto se recuerda unos segundos y después se apaga.

La referencia a Project Zomboid es **solo de comportamiento**. No se ha copiado código, Lua, configuración, arte ni recursos de ese juego; la implementación es original.

## Cambios

### Escalera con peldaños reales (`stairs.gd`)

- Cada `StairsInteractable` construye 10 peldaños isométricos con huella, contrahuella y perfil lateral lejano: **30 polígonos** por tramo. La altura dibujada cubre los 192 px de una planta.
- Se elimina el lateral cercano a la cámara: era un muro macizo que tapaba las huellas y hacía que la escalera pareciera un poste.
- El tramo se dibuja sobre el suelo (`z=-1`). Mientras el jugador lo recorre, escalera y jugador suben de orden de dibujo (`1500` y `2000`) para no quedar bajo el suelo translúcido de la planta que se revela. Al terminar o salir del tramo vuelven a su orden normal.
- La planta superior tiene un **hueco real de escalera** en las celdas `(2,-3)` y `(2,-2)`; `(2,-4)` conserva suelo como rellano. Sin el hueco, los peldaños quedaban tapados por una baldosa.

### Revelación progresiva de la planta superior (`floor_level.gd`, `floor_manager.gd`)

- `FloorLevel.set_climb_reveal(valor)` modula suelo y contenido de la planta de destino entre 0 y 1.
- `FloorManager` calcula la revelación a partir de la altura visual: `smoothstep(0.12, 1.0, altura/192)`. A media subida la planta se ve translúcida; cerca del final, completa.
- La planta que se revela se mantiene visible aunque el jugador siga en la planta inferior.
- El fundido se aplica **solo al subir**. Al bajar, la planta inferior ya está visible y no se atenúa.
- Al cambiar de planta, la revelación vuelve a 1 y se limpia el objetivo.

### Visión y memoria tipo PZ (`perception_system.gd`, `perception_darkness.gdshader`)

- Rejilla de percepción por celdas (en esta ejecución `136×136`) que guarda en una textura `R8`: `1` = visible ahora, valor intermedio = memoria, `0` = desconocido.
- Cono de visión con el `VisionComponent` existente (FOV, alcance y línea de visión contra `EdgeGrid`), más un radio corto de percepción 360° alrededor del cuerpo.
- Memoria: `memory_hold_seconds = 2.5`, `memory_fade_seconds = 1.8`, brillo de recuerdo `0.42`. Lo nunca visto se oscurece un `0.88`.
- El shader invierte la proyección 2:1 en espacio mundo y muestrea la máscara; el velo queda por encima del mundo (`z=4000`) pero por debajo de la UI (`CanvasLayer`).
- Se corrigió un fallo de la API: las celdas visibles en el último cálculo se guardan en un conjunto explícito (`_visible_now`). Antes, consultar `get_cell_visibility()` entre actualizaciones devolvía el valor de memoria (`0.42`) aunque la celda se estuviera viendo.
- `PlayerController.aim_override` permite fijar la mirada en pruebas y capturas sin depender del ratón.

### Sostén sobre el hueco (`floor_manager.gd`, `stairs.gd`)

- Al abrir el hueco, el sistema de caída automática interpretaba que no había suelo y dejaba caer al jugador al empezar a bajar.
- `StairsInteractable.supports_world_position()` indica si el jugador está dentro del pasillo de la rampa; `FloorManager` no dispara la caída en ese caso.
- La suite espera **36 fotogramas** a media bajada y comprueba que sigue en planta 1 y que no hay caída.

### Pruebas y capturas (`phaseK1_4_test.gd`, `_capture_v3.gd`)

- Nuevas comprobaciones: hueco y rellano, 30 polígonos, altura visual > 192 px, z de escalera/jugador durante la subida, revelación parcial, retorno al orden normal, bajada sin fundido de la planta inferior, sostén sobre el hueco, cono de visión y memoria con desvanecido.
- El helper de captura admite `CAPTURE_MAIN=1`, `CAPTURE_NO_PERCEPTION=1`, `CAPTURE_LOOK`, `CAPTURE_RAMP_PROGRESS` y `CAPTURE_REVEAL`.

## Resultados de esta ejecución

| Comprobación | Resultado |
|---|---|
| `phaseK1_4_test_runner` | **96 aprobadas, 0 fallidas** |
| `phaseK1_3b_test_runner` | **25 aprobadas, 0 fallidas** |
| `tools/verify.ps1` | **VERIFY: ALL PASS** (26 runners + smoke de menú) |
| `main.tscn` headless, 400 fotogramas | **exit 0**, sin errores de script |

## Evidencia visual (capturas reales, fuera de Git)

Guardadas en `C:\Users\cerbe\AppData\Local\Temp\opencode\`:

- `r10_main_stairs.png` — **escena real `main.tscn` con HUD**, jugador a media subida (`h=-96.0`), revelación `0.40`, escalera de 30 polígonos y cono de visión activo.
- `r10_stairs_down_game2.png` — bajada a media rampa (`h=+96.0`), planta 1 activa y visible, sin caída por el hueco.
- `r10_reveal_000.png`, `r10_reveal_050.png`, `r10_reveal_100.png` — misma cámara y mismo punto del tramo; la planta superior pasa de invisible (`0.00`) a translúcida (`0.50`) y a opaca (`1.00`).
- `r10_vision_visible.png`, `r10_vision_memory.png`, `r10_vision_faded.png` — la celda objetivo vale `1.000` al mirarla, `0.420` al apartar la vista y `0.000` tras el desvanecido; celdas visibles `44/48/48`.

## Limitaciones / no verificado

- La escalera es geometría 2D isométrica procedural, no una malla 3D real. Se ve con volumen por huellas, contrahuellas y perfil, pero no tiene iluminación por normales.
- La memoria es por celda de rejilla, no por objeto o habitación. Oscurece/aclara el mundo; no reconstruye una miniatura de lo recordado.
- La máscara se actualiza a 10 Hz en GDScript sobre `136×136`. No se ha medido el coste en la GPU/PC del usuario ni se afirman 60 FPS.
- La revelación de la planta superior es un fundido alfa de toda la planta, no un volumen de oclusión o portal.
- Al bajar, la sombra sigue anclada a la planta lógica superior y puede verse por encima del personaje. Se aceptó en R7; queda como posible pulido posterior.
- La validación final es visual y la debe hacer el usuario; los tests headless y las capturas no sustituyen esa puerta.
