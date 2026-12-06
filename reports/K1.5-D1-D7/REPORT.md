# K1.5–K1.9: corrección de D1–D5, D7, D8 y pruebas permanentes

Fecha: 2026-12-06
HEAD previo auditado: `b5bfadb`
Alcance: aplicar las respuestas del usuario a la auditoría (todo sí) sin tocar
el legacy K1.3d ni reabrir R12.

## Cambios

### D1 · PostProcess ya cubre la pantalla
`src/scripts/systems/post_process.gd`
- `_fit_overlay_to_viewport()` ajusta el polígono a `get_visible_rect().size`
  y se reconecta a `size_changed`.
- Antes era un quad de 2×2 px en el origen; ahora la viñeta y el grano se
  aplican al mundo.

### D3/D4 · HUD anclado
`src/scripts/ui/hud.gd`, `src/scripts/ui/action_progress.gd`
- `MoodlePanel`: 16,16 (200×184).
- `HealthPanel`: borde derecho (1060,16; 204×184) en vez de (0,16).
- `ActionProgress`: 260×72 centrada abajo (510,572), con etiqueta y barra en un
  `VBoxContainer`; antes estaba en (0,0) con tamaño 0.
- Los paneles informativos no capturan ratón (`MOUSE_FILTER_IGNORE`).

### D5 · Texto legacy solo en F3
`src/scripts/main/main.gd`, `src/scenes/main/main.tscn`
- Título, fecha, estado, necesidades y controles arrancan ocultos y solo se
  muestran con `GameState.debug_mode` (F3).
- `PromptLabel` y `ToastLabel` siguen funcionando fuera de F3.
- Título actualizado a «CTA: New Origins — Prototipo K1.9» (D10).

### D2 · Luz de la planta activa
`src/scripts/systems/light_renderer.gd`
- `_resolve_active_floor()` elige `GameState.current_floor` (o la planta activa
  del `FloorManager`) y el shader recibe **una sola** textura, la de esa planta.
- Antes el bucle asignaba la textura por planta y ganaba la última (planta 1,
  vacía), por lo que las farolas de la planta 0 no llegaban al shader.

### D7 · NPC visibles
`src/scripts/entities/npc.gd`, `src/scripts/render/character_viewport_pool.gd`,
`src/scripts/world/test_world.gd`, `src/scripts/render/character_viewport.gd`
- El pool se crea **antes** del jugador y registra el grupo `viewport_pool`.
- `acquire()` mete el `SubViewport` en el árbol (si no, su `_ready` no crea la
  escena 3D y la textura sale vacía) y activa/desactiva el render al
  adquirir/liberar.
- Cada NPC pide su viewport al pool, crea `CharacterSprite` y actualiza textura,
  dirección y estado (`walk`/`idle`).
- Animaciones: biblioteca por defecto `""` y rutas de pista relativas al
  `AnimationPlayer`; antes imprimía «Animation not found»/«Node not found».

### D8 · Frame inexistente
`src/scenes/entities/player.tscn`
- Eliminado `frame = 2` del `Sprite2D` (1 solo frame). Ya no aparece
  `Index p_frame = 2 is out of bounds`.

### D9 · Pruebas permanentes
`src/tests/phaseK1_5_tests.gd` + `phaseK1_5_test_runner.tscn`, añadido a
`tools/verify.ps1`.
- 20 comprobaciones: cobertura del PostProcess, anclajes del HUD, flujo de
  `ActionProgress`, nodo visual del NPC, selección de planta de luz y frame del
  sprite del jugador.

## Evidencia de esta ejecución

- `tools/verify.ps1`: **VERIFY: ALL PASS** (incluye `phaseK1_5_test_runner`).
- `phaseK1_5_test_runner`: **20/0**.
- `main.tscn` headless (`--quit-after 600`): **exit 0**, sin errores de script.
- Sonda en ejecución real (no headless):
  - `PostProcess` polígono `(0,0)-(1280,720)` = viewport.
  - `MoodlePanel` (16,16); `HealthPanel` (1060,16); `ActionProgress`
    (510,572) 260×72, visible con `bar=6.39` durante una acción.
  - NPC: 3 con `ViewportTexture` 128×256, `vp_in_tree=true`, `anim=walk`.
  - Luz: `active_floor=0`, `used_g0=true`, `used_g1=false`,
    `grid0 max=0.9`, `grid1 max=0.0`.
- Capturas en `C:\Users\cerbe\AppData\Local\Temp\opencode\`:
  - `k15_main_day.png`: HUD superior derecho, sin texto legacy, NPC y objetos.
  - `k15_main_night.png`: noche con viñeta visible y farolas encendidas.
  - `k15_hud_action.png`: NPC (María) y jugador; barra «Auditoria HUD»
    centrada abajo.
  - `k15_npc_framed.png`: NPC y jugador dentro del bar.

## Pendiente / no verificado

- **D6** (menú contextual sin disparador) no estaba en el lote aprobado; sigue
  abierto.
- El **fallback 8-dir pre-renderizado** del pool existe pero no se usa: los NPC
  usan el viewport 3D en vivo. Para LOD con muchos NPC habrá que activar el
  fallback.
- No se ha probado con teclado/ratón real (F3, E, clic derecho) en esta
  ejecución; solo llamadas directas y capturas.
- Rendimiento con decenas de NPC/vehículos: no medido.
