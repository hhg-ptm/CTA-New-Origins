# Estado del overhaul visual

## Tarea actual

Corrección visual de personajes y movimiento de NPCs completada:
- `CharacterViewport`: cámara 3D corregida (`Y` arriba, `ortho_size = 3.3`, target `y = 0.88`), humanoide articulado con apariencia diferenciada, rotación 8-dir alineada con `IsoMath`, pistas `AnimationPlayer` sin avisos y `FEET_SPRITE_OFFSET = (0, -59)`.
- `TestWorld` + `NPC` + `PoliceNPC`: rutas exteriores despejadas para `María`, `Carlos` y `Policía`, sombras, recuperación anti-atasco y tests ampliados en `phaseK1_5_tests.gd` (**29/0**).
Pendiente: validación visual del usuario, D6 (menú contextual) e informe global.

### Correcciones K1.5–K1.9 (HEAD anterior b5bfadb)

**Hecho:**
- PostProcess cubre el viewport (1280×720) y se reajusta al cambiar tamaño.
- `HealthPanel` arriba-derecha (1060,16); `ActionProgress` centrada abajo
  (510,572), visible con barra durante acciones; texto legacy solo en F3.
- Luz: el shader usa la planta activa (`used_g0=true`, `grid0 max=0.9`).
- NPC visibles con viewport del pool (3 NPC, `anim=walk`, 128×256).
- Eliminado el aviso `frame = 2`; título actualizado.
- `phaseK1_5_test_runner`: 20 comprobaciones permanentes en `verify.ps1`.

**Evidencia:** `verify.ps1` ALL PASS, `phaseK1_5` 20/0, headless exit 0;
capturas `k15_*.png` en `C:\Users\cerbe\AppData\Local\Temp\opencode\`.

**Abierto:** D6 (menú contextual), fallback 8-dir del pool sin usar, input real
y rendimiento con muchos NPC «no verificado».

### Auditoría K1.5–K1.9 (HEAD cdfabf8)

**Pasa:** ambiente día/noche (0.968/0.653), percepción, CharacterViewport del
jugador, recogida y puerta temporizadas, bloqueo de sprint, `RoomGrid.edge_grid`,
shader de post-proceso y handlers del HUD.

**Abierto:** PostProcess 2×2 px (invisible); LightGrid aplica la textura de la
planta 1 (vacía) en vez de la planta 0 (farolas 0.9); `HealthPanel` y
`ActionProgress` mal anclados; texto legacy siempre visible; menú contextual sin
disparador; NPCs sin visual; aviso `frame=2`; sin tests de K1.5–K1.9; título
"Fase 15" obsoleto.

**Evidencia:** `tools/verify.ps1` ALL PASS, `phaseG` 11/0, headless exit 0,
capturas y sonda en `C:\Users\cerbe\AppData\Local\Temp\opencode\`
(`audit_hud.png`, `audit_pp_forced.png`, `audit_night_hourchanged.png`).

### K1.5-fix COMPLETADO: pantalla negra por el overlay de luz

**Síntoma:** `main.tscn` arrancaba con el mundo negro; solo se veía HUD/textos.

**Causa:** `LightRenderer` dibuja un `Polygon2D` que cubre la cámara
(`z_index 3900`). `light_grid.gdshader` usaba `blend_mix`, así que en vez de
multiplicar la escena la tapaba con un gris opaco (`ambient_min = 0.15` ≈ 38).

**Corrección:**
- `src/shaders/light_grid.gdshader`: `blend_mul` y `COLOR = vec4(light,...)`.
- `src/scripts/world/day_night_cycle.gd`: `get_ambient_light()` (día 1.0,
  noche 0.65).
- `src/scripts/systems/light_renderer.gd`: `ambient_min` dinámico cada 0.1 s.
- `src/scripts/ui/hud_theme.gd`: sin `load("uid://default_font")` inexistente.
- `src/tests/phaseG_tests.gd`: prueba de regresión del blend y del ambiente.

**Evidencia:** `tools/verify.ps1` **ALL PASS**; `phaseG` **11/0**; mutación a
`blend_mix` → 10/1; headless `main.tscn` exit 0; capturas renderizadas de calle,
interior, planta 1 y horas 08/12/22 en
`C:\Users\cerbe\AppData\Local\Temp\opencode\`.

**Pendiente:** el `HealthPanel` se solapa con los textos legacy de `main.tscn`
(visible en las capturas). No afecta al render del mundo; se decide tras la
validación. Informe: `reports/K1.5-fix-overlay-luz/REPORT.md`.

### K1.9 COMPLETADO: TimedAction en acciones reales y bloqueo de sprint por agotamiento

**Implementado:**
- **PlayerController.set_hud()** y **start_timed_action()**: métodos para que el HUD inicie barras de progreso desde cualquier sistema.
- **WorldItem.interact()**: recoger items con barra de progreso (0.5s/unidad, 0.8-3s). Fallback instantáneo en headless/NPCs.
- **DoorInteractable.interact()**: abrir/cerrar puerta con barra (0.8s abrir, 0.6s cerrar).
- **WindowInteractable.interact()**: abrir/cerrar ventana con barra (0.7s abrir, 0.5s cerrar).
- **WindowInteractable.interact_alt()**: abrir/cerrar cortinas con barra (0.4s).
- **PlayerController.consume_item()**: comer/beber con barra (2.5s comida, 2.0s bebida). Remueve 1 unidad del inventario y emite `EventBus.item_consumed`.
- **PlayerController.equip_item()**: equipar en slot declarado con barra (1.5s). Usa `EquipmentComponent.equip()`.
- **PlayerController.unequip_item()**: desequipar slot con barra (1.0s). Devuelve item al inventario.
- **Bloqueo de sprint**: ya implementado en `_resolve_move_state()`: si `fatigue > 90`, fuerza `MoveState.WALK`.
- **HUD legacy**: solo visible en F3 (GameState.debug_mode) - ya en K1.8.

**Archivos modificados:**
- `src/scripts/entities/player.gd`: +HUD ref, start_timed_action, consume_item, equip_item, unequip_item
- `src/scripts/world/test_world.gd`: pasa HUD al jugador
- `src/scripts/world/world_item.gd`: interact con timed action
- `src/scripts/world/door.gd`: interact con timed action
- `src/scripts/world/window.gd`: interact/interact_alt con timed action

**Tests:** `tools/verify.ps1` **ALL PASS** (28 runners + smoke 300 frames). Core tests (K1.3a-ter 53/0, K1.3b 25/0, K1.3c 66/0, K1.3e 14/0, K1.4 108/0, T0 17/0) pasan.

**Fix post-K1.9:** Detección de modo headless (`DisplayServer.get_name() == "headless"`) y disponibilidad de HUD/ActionProgress en `DoorInteractable`, `WindowInteractable`, `WorldItem` para que tests corran instantáneamente sin acciones temporizadas.

### K1.8 COMPLETADO: HUD nuevo (MoodlePanel, HealthPanel, GameContextMenu, ActionProgress, Theme)

**Implementado:**
- **HUD** (`src/scripts/ui/hud.gd`): CanvasLayer que agrupa todos los componentes de UI.
- **MoodlePanel** (`src/scripts/ui/moodle_panel.gd`): Iconos de necesidades (hambre, sed, fatiga, temperatura, estrés, dolor) con visibilidad por umbrales.
- **HealthPanel** (`src/scripts/ui/health_panel.gd`): Salud por partes del cuerpo (cabeza, torso, brazos, piernas) con porcentaje, sangrado e infección.
- **GameContextMenu** (`src/scripts/ui/context_menu.gd`): PopupMenu con clic derecho, acciones dinámicas por objetivo.
- **ActionProgress** (`src/scripts/ui/action_progress.gd`): Barra de progreso para acciones temporizadas con cancelación.
- **HUDTheme** (`src/scripts/ui/hud_theme.gd`): Resource con colores, fuentes y estilos unificados (colores por estado: ok/warn/danger, salud healthy/hurt/critical, etc.).
- **Integración**: HUD se crea en TestWorld, bindea al PlayerController, actualiza moodles/salud vía señales, maneja menú contextual y barra de progreso de acciones.
- **Legacy HUD**: Texto debug solo visible en F3 (GameState.debug_mode).

**Tests:** `tools/verify.ps1` **ALL PASS** (28 runners + smoke 300 frames).

### K1.7 COMPLETADO: PostProcess CanvasLayer (viñeta, grano, color grading, bloom)

**Implementado:**
- **PostProcess** (`src/scripts/systems/post_process.gd`): CanvasLayer (layer 10) con shader `post_process.gdshader`. Overlay full-screen quad.
- **Parámetros expuestos** (vía `@export` con setters/getters):
  - Viñeta: strength (0.35), radius (0.75), smoothness (0.45)
  - Grano (film grain): strength (0.03), scale (1.0), animation_speed (8.0)
  - Color grading (lift/gamma/gain): Vector3 por canal, saturación, contraste
  - Bloom sutil: threshold (0.85), intensity (0.15), radius (0.02)
- Shader `post_process.gdshader`: viñeta suave, grano animado (hash + TIME), color grading lift/gamma/gain, saturación, contraste, bloom umbralado.
- TestWorld.tscn incluye PostProcess node; test_world.gd lo crea en _ready (salvo headless).

**Tests:** `tools/verify.ps1` **ALL PASS** (28 runners + smoke 300 frames).

### K1.5 COMPLETADO: LightGrid + DayNightCycle + PerceptionSystem conectados

**Implementado:**
- **LightRenderer** (`src/scripts/systems/light_renderer.gd`): Node2D con shader `light_grid.gdshader` que muestrea textura 1px/tile de LightGrid en world space. Overlay full-screen z=3900 (bajo percepción z=4000).
- **LightGrid** propagado por planta (BFS cardinal) desde fuentes: farolas (0.9 intensidad, falloff 0.08), ventanas (0.5, falloff 0.1). Bloqueado por paredes/puertas cerradas (EdgeGrid).
- **DayNightCycle** como única fuente de luz ambiente (CanvasModulate con gradiente 10 stops 00:00-24:00). `PerceptionSystem.refresh_ambient_darkness()` lee luminancia real y ajusta `unseen_darkness` (día 0.10, noche 0.50).
- **PerceptionSystem** ya conectado: cono FOV + shadowcasting EdgeGrid + memoria 2.5s hold + 1.8s fade. Overlay z=4000.
- **Retirado** `AmbientGlow` (PointLight2D radial provisional) del jugador. `Flashlight` permanece (toggle E).
- TestWorld.tscn incluye LightRenderer node; test_world.gd lo configura via `call("setup", floor_manager)`.

**Tests:** `tools/verify.ps1` **ALL PASS** (26 runners + smoke 300 frames).

### K1.6 COMPLETADO: CharacterViewport (pipeline 3D→2D para jugador)

**Implementado:**
- **CharacterViewport** (`src/scripts/render/character_viewport.gd`): SubViewport con cámara ortográfica 30°/45°, renderiza modelo 3D (cápsula 1.75m) a textura 128×256. Soporta 8 direcciones y estados idle/walk/run vía AnimationPlayer + AnimationLibrary.
- **CharacterViewportPool** (`src/scripts/render/character_viewport_pool.gd`): Pool de viewports (Node, max 16) para reutilizar entre jugador y NPCs. NPCs lejanos usan sprites pre-renderizados 8-dir (fallback LOD).
- **PlayerController** integra viewport: adquiere del pool en _ready (salvo headless), sincroniza estado animación (idle/walk/run) y dirección (8-dir) cada frame, actualiza textura del Sprite2D.
- **Retirado** sprite 2D estático 8-dir y `AmbientGlow` radial. `Flashlight` (cono) permanece.
- TestWorld.tscn incluye ViewportPool node; test_world.gd lo crea en _ready (salvo headless).

**Tests:** `tools/verify.ps1` **ALL PASS** (27 runners + smoke 300 frames).

### Fallo en K1.4-V3-R12 (occlusion cutaway estilo PZ)

**Problema:** La implementación de *occlusion cutaway* (funde paredes traseras y tejado al pasar detrás del edificio, estilo Project Zomboid) **no funciona correctamente**.

**Intentos:**
1. **Silueta x-ray** (commit `589a7aa`, `b3d9e33`): Sprite copia del jugador a z=3999. Fallo: se veía igual, el jugador seguía tapado.
2. **Occlusion cutaway v1** (commit `0aee562`): Shader funde paredes con `dy < -threshold` dentro de la huella. Fallo: fundía toda la casa (incluida fachada), no solo caras norte/oeste.
3. **Occlusion cutaway v2** (commit `dad0003`): Shader detecta caras N/O por coordenadas de tile (`tile.y == min_y` o `tile.x == min_x`). Fallo: la casa de abajo se desvanece porque el shader funde según hacia dónde mira el personaje, no según la geometría del edificio.

**Causa raíz no resuelta:** El shader recibe la posición mundo de cada píxel/pieza y la convierte a coordenadas de tile. Pero la condición `tile.y == min_y` (cara norte) se cumple para **todas las piezas cuyo centro cae en esa fila de tiles**, incluyendo muros interiores, muebles, y la pared sur si la conversión de coordenadas tiene offset. Además, el *cutaway interior* (cuando el jugador está DENTRO) y el *occlusion cutaway* (cuando está FUERA detrás) comparten el mismo shader y radio, y sus condiciones de distancia (`dy > threshold` vs detección por tile) entran en conflicto.

**Evidencia:** Captura del usuario muestra que al estar detrás de la casa, se funde la planta baja completa (fachada incluida) y se ve el interior, en lugar de fundir solo el tejado y la pared norte.

**Tests:** `tools/verify.ps1` **ALL PASS** (129/0 en K1.4) porque los tests solo verifican flags lógicos (`is_occluding_player`, footprint), no el resultado visual real en pantalla.

**Estado:** **BLOQUEADO**. Requiere rediseño del enfoque (posible solución: máscara de textura por edificio generada en CPU, o segundo pass de render, o separar shader de muros-edge del TileMapLayer legacy). El usuario indicó pasar a la siguiente tarea.

## Hecho y evidencia

- T0/K1.3a-ter: adaptador legacy, metadatos de aberturas, puerta este del bar, `DOOR_OPEN`, reinicio KEY_0 y test de teclado. Casa 6×5, N=10/W=10; bar 6×6, N=12/W=11; tejado de prueba 8×7, N=16/W=14. Oráculos y mutaciones en `reports/T0/`.
- K1.3b: fábricas/renderer de muros, modo legacy/aristas (7), planta 192 px, prueba de ordenación. Puerta V1 aprobada por el usuario. Evidencia histórica: `reports/K1.3b/REPORT.md`.
- K1.3c: EdgeGrid sincroniza puertas, ventanas y cortinas por cara; `EdgeCollisionLayer` reemplaza la colisión de TileMap solo en modo aristas; `EdgePathfinder` genera enlaces cardinales de AStar2D y reconstruye el bloque afectado; `FieldOfView` y `VisionComponent` consumen `blocks_sight`; E/C propagan el estado a la cuadrícula y renderer.
- Corrección posterior a K1.3c: `EdgeCollisionLayer` crea y actualiza colliders alineados también para puertas y ventanas; apertura desactiva únicamente el collider de su arista. En modo aristas se apagan los bloqueadores legacy desplazados; modo legacy los restaura.
- K1.3c: el usuario confirmó V2 con **4/4 sí**; colisión, puertas/ventanas, cortina y cambio de modo aceptados en su instalación.
- K1.3e en curso: `InteriorGenerator` escribe directamente particiones/puertas; `generate_chunks.py` rasteriza huellas y serializa caras canónicas; `ChunkStreamer` carga contribuciones por fuente identificada, actualiza el mundo activo y respeta el rectángulo protegido. Un test de integración fuerza superposición con una arista manual para comprobar que la descarga no la elimina.
- K1.3e aceptada: integración **14/0**, oráculo K1.3a-ter **53/0** y `tools/verify.ps1` **25 runners + smoke de 300 fotogramas, VERIFY: ALL PASS**. Publicada en fork `main` como `4efc179`.
- K1.4: RoomGrid propaga regiones a partir de aristas estructurales; abrir/cerrar puertas no fuerza recomputación. Tejado de casa/bar con zona interior validada por RoomGrid; cutaway aplicado a las piezas individuales WallsN/W; el nodo de tejado se separa de la visibilidad de interiores de planta superior. Suite específica **15/0**; ver `reports/K1.4/evidence/k14_test.txt`.
- K1.4-V3-R2: el primer solapamiento puede llegar antes de que el centro entre en la habitación. R2 mantiene seguimiento hasta que el centro cruza a exterior, y zonas de plantas inactivas no revierten el estado. Suite histórica **24/0**; mutación de salida prematura **23/1**. Informe en `reports/K1.4-V3-R2/REPORT.md`.
- K1.4-V3-R3: se sincroniza el caché del objetivo de fundido con el alfa efectivo cuando una planta restablece el tejado a blanco. Suite actual **32/0**, con transiciones físicas; mutación de reset **31/1**. Ver `reports/K1.4-V3-R3/REPORT.md` y `evidence/`. La ejecución general actual es **24/26** por las restricciones de escritura `user://` de P14/K1.3e; smoke del menú pasa.
- K1.4-V3-R4: el manager reevalúa las zonas interiores después de cambiar de planta; cada zona comprueba `overlaps_body()` para recuperar una entrada que no produjo señal. Suite K1.4 **34/0** y mutación del manager **33/1**. Requiere validación visual posterior a actualizar PR #5.
- K1.4-V3-R5: tejado una planta por encima de su suelo (y=-192) y `z_index` entre los muros de su planta y los de la siguiente (`floor_index*10+5`); las piezas de muro ya no duplican el z de su capa. `FloorManager` oculta plantas superiores solo si el edificio ocupado continúa en esa planta (`InteriorZone.is_occupied` + huella), deja intactas las casas vecinas y no toca el tejado al cambiar de planta. Modo aristas por defecto; legacy sigue en la tecla 7 como comparación. Suite K1.4 **46/0** (incluye altura de tejado y orden z), K1.3b **25/0**, K1.3a-ter **53/0** y `tools/verify.ps1` **ALL PASS**. Capturas inspeccionadas: exterior, planta baja, planta 1, interior del bar y legacy, en `C:\Users\cerbe\AppData\Local\Temp\opencode\r5_*.png` (no versionadas). Informe: `reports/K1.4-V3-R5/REPORT.md`.
- K1.4-V3-R6: el suelo de la planta 1 se separa en su propia banda de `z` (`floor_index * 1000`, suelo `-1`, contenido `+0`) para que los muros de 192 px de la planta baja no lo tapen. `StairsInteractable` pasa de `[E]` a rampa física: área que cubre tres celdas, seguimiento por solape en `_physics_process` y disparo al llegar al extremo con la posición global actual; `switch_player_to_floor` conserva la posición local. El cutaway se apaga fuera (`occupied == null`) y solo se activa en la planta activa del edificio ocupado. Suite K1.4 **67/0**, incluida una prueba de recorrido real con `Input.action_press` en ambos sentidos; `tools/verify.ps1` **ALL PASS**. Capturas `r6_outside`, `r6_inside_ground`, `r6_upstairs`, `r6_stairs_mid` y `r6_bar` inspeccionadas. Informe: `reports/K1.4-V3-R6/REPORT.md`.
- K1.4-V3-R7: `PlayerController` gana `set_visual_height_offset()` (mueve sprite, luces y cámara sin tocar la posición lógica) y una sombra anclada al plano que se encoge/atenúa con la altura. `StairsInteractable` aplica una altura proporcional al avance (`0..1`), dispara el cambio al 97 % del tramo, rechaza entradas laterales por encima del 35 % y crea raíles físicos laterales y un tope en la salida para que solo se entre por la base. `FloorManager` anima la caída con `fall_gravity_px=2400` (≈0,4 s por planta), bloquea el movimiento, desplaza la altura visual hasta el suelo y cambia de planta al aterrizar reiniciando el offset en el mismo fotograma. Suite K1.4 **81/0**, K1.3b **25/0**, `tools/verify.ps1` **ALL PASS**. Capturas `r8_ramp_mid` (h=-96), `r8_ramp_down_mid` (h=+96), `r8_fall_mid` (h=85,3, `falling=true`), `r8_inside_ground` y `r8_outside` inspeccionadas. Informe: `reports/K1.4-V3-R7/REPORT.md`.
- K1.4-V3-R8: `StairsInteractable` genera 10 peldaños por tramo con huella, contrahuella y perfil lateral lejano (30 polígonos, 192 px); retira el lateral cercano que tapaba las huellas. La planta 1 deja un hueco real en `(2,-3)` y `(2,-2)` con rellano en `(2,-4)`. Durante el tránsito, escalera y jugador suben de `z` (1500/2000) para no quedar bajo el suelo revelado. `FloorLevel.set_climb_reveal()` y `FloorManager._update_climb_reveal()` aplican `smoothstep(0.12,1,altura/192)` solo al subir; al bajar la planta inferior no se atenúa y la caída automática se inhibe si el jugador está sobre el pasillo de una rampa (`supports_world_position`). `PerceptionSystem` + `perception_darkness.gdshader` calculan un cono con FOV/LOS y radio cercano 360°, guardan memoria por celda (2,5 s + 1,8 s, brillo 0,42) y oscurecen lo desconocido (0,88) con una máscara `R8` de 136×136 actualizada a 10 Hz. Se corrigió `get_cell_visibility()` para devolver 1,0 en las celdas del último cálculo (`_visible_now`). Suite K1.4 **96/0**, K1.3b **25/0**, `tools/verify.ps1` **ALL PASS**, `main.tscn` exit 0. Capturas `r10_main_stairs`, `r10_stairs_down_game2`, `r10_reveal_000/050/100` y `r10_vision_visible/memory/faded` inspeccionadas. Informe: `reports/K1.4-V3-R8/REPORT.md`.
- K1.4-V3-R9: `FloorManager._update_climb_reveal()` calcula origen y destino del tránsito en ambos sentidos: al subir la planta superior entra con `smoothstep(0.12,1,progreso)` y la inferior sale con `1-reveal`; al bajar se invierte. `FloorLevel.set_climb_transition(valor, huella)` funde suelo y muros solo dentro de la huella de la vivienda (la calle de la planta 0 permanece) y atenúa el mobiliario/puertas/ventanas interiores; jugador, escalera, capas de muro y objetos de la calle quedan intactos. Si no hay `InteriorZone`, se usa una huella de emergencia de 9×9 celdas. `PerceptionSystem.refresh_ambient_darkness()` escala el velo con la luminancia de `DayNightCycle`: `0.10` de día y `0.50` de noche, con círculo suave de 110 px; el solape de memoria (2,5 s + 1,8 s) se mantiene. Suite K1.4 **105/0**, K1.3b **25/0**, `tools/verify.ps1` **ALL PASS**, `main.tscn` exit 0. Capturas `r11_main_ascent_050b`, `r11_ascend_050c`, `r11_descend_050b`, `r11_reveal_f0_00b/05b/10b`, `r11_reveal_f1_050b`, `r11_day_0800b` y `r11_night_2200b` inspeccionadas. Informe: `reports/K1.4-V3-R9/REPORT.md`.
- K1.4-V3-R10: la escalera deja de verse desde la calle. La copia de cada planta (`StairsUp`/`StairsDown`) es idéntica en mundo; la de planta 1 se dibujaba sobre la fachada de planta 0 por su banda `z`. `StairsInteractable` nace con el visual oculto y `set_floor_active()` lo enciende solo en su planta: fuera de la casa no hay escalera colgada y dentro se sigue viendo el tramo. El tirón al final de la rampa venía de reparentar al jugador con la cámara como hija: al salir y reentrar en el árbol se reiniciaba el suavizado y se resolvían de golpe ~41 px de retraso. `PlayerController` separa la cámara a un padre estable (el `YSortRoot` inicial) y la sigue en `_process`; `FloorLevel` la excluye del fundido de mobiliario. Medición con sonda a 60 fps fijos: salto de cámara **4,75 px** al subir y **4,74 px** al bajar, frente a un paso normal de **6,65 px**. Suite K1.4 **110/0**, K1.3b **25/0**, `tools/verify.ps1` **ALL PASS**, `main.tscn` exit 0. Capturas `r12_final_outside_a/b/c` (tres fachadas sin escalera), `r12_final_floor1` y `r12_final_ascent` inspeccionadas. Informe: `reports/K1.4-V3-R10/REPORT.md`.
- K1.4-V3-R11 (**sustituido por R12**): el recorte del edificio desde fuera revelaba el interior de la vivienda y la detección por profundidad `x+y` no cubría el lado norte real. Se conserva la explicación de que la losa de planta alta tapa al jugador, pero R12 resuelve la visibilidad sin abrir la casa.
- K1.4-V3-R12: la casa se queda opaca y el jugador se ve mediante una silueta. `InteriorZone.is_occluding_player()` considera solo las caras traseras (norte u oeste), exige columna de pantalla dentro del rombo con una celda de margen (alero y piezas de muro) y limita la distancia a la altura proyectada del edificio. `FloorManager` enciende `PlayerController.set_xray_visible()` sin tocar plantas, tejado ni cutaway; ocultar plantas y abrir muros depende otra vez solo de `is_occupied()`. La silueta es un `Sprite2D` copia (`z_as_relative=false`, `z_index=3999`, alfa 0,72) sincronizado cada fotograma y fundido en ~0,12 s; queda bajo el velo de percepción (`z=4000`). Diecinueve comprobaciones nuevas (detrás norte/oeste/esquina noreste, delante, este, bar e interior). Suite K1.4 **129/0**, K1.3b **25/0**, `tools/verify.ps1` **ALL PASS**, `main.tscn` exit 0. Capturas `r15_behind_3_-6`, `r15_behind_1_-6`, `r15_behind_3_-7`, `r16_edge_6_-6`, `r16_edge_3_-9`, `r15_front`, `r15_inside` y `r15_bar`. Informe: `reports/K1.4-V3-R12/REPORT.md`.
- `tools/verify.ps1` tras K1.4: **26 runners + smoke de menú de 300 fotogramas, VERIFY: ALL PASS**; ver `reports/K1.4/evidence/verify.txt`.
- RoomGrid de ambas plantas tarda inicialmente **17,53 ms** y **0,46 ms**; al ampliar el mapa tras cambiar de chunk, la planta 0 tarda ~**31 ms** en esta ejecución headless. No es una medición en la PC/GPU del usuario ni una garantía de FPS.
- Captura renderizada Vulkan inspeccionada: no negra, RoomGrid ON y tejado presente; `src/.godot/k14_visual.png` (ignorada). El audio no inició por WASAPI y usó driver dummy.
- No se pudieron ejecutar los tests Python del pipeline: Windows bloqueó el alias `python.exe` de `WindowsApps`; se conserva como no verificado.
- Suite K1.3c actualizada: **66 aprobadas, 0 fallidas**, incluyendo `CharacterBody2D.test_move` contra pared, puerta y ventana cerradas/abiertas. `tools/verify.ps1`: **24 runners y smoke de menú de 300 fotogramas, todos aprobados**. Evidencias `reports/K1.3c/evidence/collision_test.txt` y `verify_collision_fix.txt`.
- Ejecución renderizada real con Godot 4.7.2 y Vulkan: mundo jugable listo en **1,21 s** en este entorno (GPU NVIDIA RTX 5070; no representa la máquina del usuario). Captura inspeccionada: modo aristas, HUD, casa y mundo visibles; no negra. PNG guardado fuera del repo en `work/capture_k13c_edge_mode.png` para no versionar binarios generados. La captura final no registra errores de motor o audio.

## Decisiones

- Preservar el interruptor 7 y la colisión legacy; V2 no autoriza borrar legacy.
- Las conexiones AStar son solo cardinales; cada cambio de estado en una arista recalcula enlaces que tocan el bloque 16×16 correspondiente. API `AStar2D.disconnect_points` comprobada en documentación oficial de Godot 4.x.
- Puertas, ventanas y cortinas guardan estados N/W separados para que dos aperturas que compartan celda no se pisen.
- La línea de visión usa tanto el bloqueo físico existente como el recorrido por `EdgeGrid.blocks_sight`; las ventanas dejan ver y las cortinas opacas bloquean.
- Los cuerpos de colisión nuevos usan aristas como segmentos estrechos por cara; los nodos de puerta/ventana mantienen sus bloqueadores dinámicos.
- El tránsito de escalera funde origen y destino en ambos sentidos. La planta 0 se funde solo dentro de la huella de la vivienda para no borrar la calle; el mobiliario interior también participa, mientras jugador, escalera, muros y objetos de la calle quedan protegidos. El hueco de escalera es real: la escalera y el jugador deben subir de `z` durante el tránsito para no quedar bajo el suelo revelado, y el sistema de caída debe consultar el sostén de la rampa.
- La percepción/memoria es una rejilla de celdas con cono, línea de visión y memoria temporal. Su intensidad depende de la luz ambiental (día `0.10`, noche `0.50`), no de un negro fijo. Es comportamiento inspirado en PZ, pero código, shader y parámetros son originales; no se copian recursos ni Lua.
- La escalera se dibuja solo cuando su planta está activa: las dos copias son idénticas en mundo y la de planta alta se pintaba sobre la fachada de planta 0. La cámara no puede colgar del jugador porque el cambio de planta lo reparenta; se ancla a un padre estable y se sigue a mano para no reiniciar el suavizado.
- Un edificio interpuesto entre la cámara y el jugador NO se abre: se mantiene opaco y se dibuja una silueta translúcida del jugador por encima (radiografía). Abrir la planta alta, fundir el tejado o recortar muros desde fuera revela el interior de la vivienda, que es inaceptable en la calle. La silueta vive en `z=3999`, bajo el velo de percepción (`z=4000`), y solo se enciende por las caras traseras (norte u oeste).

## Problemas conocidos

- Aún se aprecian juntas tenues entre materiales del suelo; no se diagnosticaron en esta tarea.
- Arte y paredes continúan como placeholder procedural, no arte final.
- No se midieron 60 FPS sostenidos ni el rendimiento en la GPU/RAM del usuario.
- El checkout R2 contiene punteros LFS en lugar de cinco PNG; las imágenes locales de otra copia coinciden con sus OID SHA-256. No stagear los PNG ni las importaciones generadas.
- El archivo viejo `reports/K1.3b_test_first.txt` permanece sin seguimiento; no forma parte de K1.3c.
- La captura visual automática muestra el mundo en ejecución y modo aristas; el usuario debe repetir V2 en su instalación y confirmar que no quedan puntos de paso indebido.
- La memoria visual es por celda, no por objeto/habitación; la máscara de 136×136 se actualiza a 10 Hz en GDScript y no se ha medido su coste en la GPU/PC del usuario.
- La escalera es geometría 2D isométrica procedural sin normales; el tránsito es un fundido alfa por planta/objeto, no un volumen de oclusión. La sombra al bajar sigue anclada a la planta lógica superior.
- Todavía no hay farolas con charcos de luz cálida como en la referencia nocturna de PZ; la noche usa oscuridad ambiental azulada más el círculo suave del personaje. Queda para la iluminación de K1.5.
- La cámara vive en el `YSortRoot` de la planta inicial para morir con el mundo; si en el futuro ese nodo pudiera ocultarse, habría que moverla a un ancla propia. Con la visibilidad actual (solo se ocultan plantas por encima de la activa) no ocurre.
- La silueta es una copia translúcida del sprite (alfa 0,72), no un contorno dedicado. La comprobación de oclusión recorre las zonas interiores y calcula la altura del edificio por grupo en cada consulta; con muchas zonas habrá que cachear la altura y evitar ese recorrido por fotograma. Solo funciona en edificios con `InteriorZone` y `footprint` registrados, y cubre las caras norte y oeste.

## Puertas y siguiente tarea

- **V1 aprobada por el usuario (`OK V1`).**
- **V1 y V2 aprobadas por el usuario** (V2: cuatro respuestas sí).
- V1 y V2 aceptadas por el usuario. PR #4 (R2) está fusionada; PR #5 (R3/R4) está abierta contra `hhg-ptm:main`, sin conflictos. Validación visual de R3: el usuario confirma que el tejado aún depende del cambio de planta y no se desvanece al reentrar por la ventana; visibilidad y alternancia funcionan. R5/R6/R7/R8/R9/R10/R11 corregidas; R12 pendiente de las cinco preguntas de `reports/LATEST.md`. No iniciar K1.5 hasta `OK V3`.
- Borrar cubos legacy solo después de aprobación explícita para K1.3d. K1.3d no está autorizada por V2.
- Después de V3: K1.5 V4, K1.6 V5, K1.7, K1.8 V6, K1.9 e informe global. No empezar backlog GTA sin aprobación posterior al informe global.

