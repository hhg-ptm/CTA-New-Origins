# K1.5-D10 — LOD/fallback 8-dir de NPC

Fecha: 2026-12-08
HEAD previo: `a8f0467` (K1.5-D9, menú contextual)
Pendiente abordado: **LOD/fallback 8-dir de NPC** (el fallback existía pero nunca se activaba).

## Diagnóstico

- `CharacterViewportPool.pre_render_all_fallbacks()` existía pero **no se llamaba desde ningún sitio**.
- Cada NPC adquiría su `CharacterViewport` en `_ready()` y **nunca lo devolvía** hasta salir del árbol; el LOD solo reducía la frecuencia de simulación a partir de 800 px.
- Todos los NPC mantenían un SubViewport 3D renderizando cada frame aunque estuvieran fuera de pantalla.
- Los guardas `OS.has_feature("headless")` del proyecto **no funcionaban en Godot 4.7.2**: con `--headless`, `DisplayServer.get_name()` es `"headless"` pero la feature devuelve `false`. Eso hacía que los tests crearan viewports con el renderer dummy y, al añadir la pre-renderización, provocaba `Parameter "t" is null`.

## Cambios

### `src/scripts/entities/npc.gd`
- Nuevos umbrales con histéresis: `lod_live_distance = 560`, `lod_fallback_distance = 680`.
- `should_use_fallback(distance, currently_fallback)` decide el modo.
- Al superar el umbral lejano, **pre-renderiza una sola vez** los 8 ángulos en idle/walk/run (`pre_render_fallbacks`), copia las texturas al NPC, las limpia del viewport y lo **devuelve al pool**.
- Al acercarse por debajo del umbral cercano, vuelve a adquirir un viewport y reaplica apariencia/accesorios.
- La simulación y la dirección visual siguen actualizándose en modo fallback (el sprite 8-dir cambia de ángulo al caminar).
- Nuevos métodos de sonda: `is_using_fallback()`, `is_fallback_ready()`, `has_live_viewport()`.

### `src/scripts/render/character_viewport.gd`
- `clear_fallback_sprites()` para no retener 24 texturas por viewport reutilizado.
- Detección headless corregida (ver abajo).

### Detección headless (bug de base)
- Sustituido `OS.has_feature("headless")` por `DisplayServer.get_name() == "headless"` en
  `player.gd`, `test_world.gd`, `npc.gd`, `character_viewport.gd`, `perception_system.gd` y
  `light_renderer.gd` (11 sitios). Los tests ya no crean SubViewports ni overlays inútiles.

### Tests
- `phaseK1_5_tests.gd`: `_test_npc_lod_thresholds` comprueba los cuatro casos de la histéresis.
- Nueva sonda `src/tests/visual/_npc_lod_probe.gd/tscn`.

## Evidencia de esta ejecución

- `phaseK1_5_test_runner`: **44 passed, 0 failed** (antes 40).
- `tools/verify.ps1`: **VERIFY: ALL PASS** (sin errores de textura en headless).
- Sonda de LOD sobre la escena principal (`_npc_lod_probe.tscn`):
  - Inicio: `pool={"available":0,"in_use":4}` (jugador + 3 NPC).
  - Jugador alejado 25 frames después: María, Carlos y Policía `ready=true fallback=true live=false tex=ImageTexture`; `pool={"available":3,"in_use":1}`.
  - Jugador junto a María: `fallback=false live=true tex=ViewportTexture`, `pool={"available":0,"in_use":4}`.
- Captura con los NPC de vuelta en vivo: `C:\Users\cerbe\AppData\Local\Temp\opencode\k15_lod_npc_near.png`.

## Segundo pase (D10b): zancada en el fallback

### Diagnóstico
- El fallback guardaba **una sola pose** por estado y dirección. En `walk` era el instante en que se capturó, con una pierna adelantada: el NPC se desplazaba con esa pose fija, es decir, deslizándose.
- `pre_render_fallbacks` tampoco fijaba el tiempo de la animación, así que la pose dependía del frame en que cayera la captura.

### Cambios
- `character_viewport.gd`: el fallback pasa a guardar **varios fotogramas** por estado (`idle=1`, `walk=4`, `run=4`) y dirección. La captura fija el tiempo con `AnimationPlayer.seek(t, true)` para muestrear la zancada en 0 %, 25 %, 50 % y 75 % del ciclo.
- `get_fallback_frame_count()` / `get_fallback_frame_duration()` exponen el número de fotogramas y los segundos entre ellos (derivados de la longitud real de la animación).
- `npc.gd`: guarda las listas de texturas y reproduce el ciclo de `walk`/`run` con `get_physics_process_delta_time()`; `idle` sigue siendo una pose fija.

### Evidencia (D10b)
- `phaseK1_5_test_runner`: **44 passed, 0 failed**.
- `tools/verify.ps1`: **VERIFY: ALL PASS**.
- `_npc_lod_probe.tscn`: `walk_frames=4`, `npcs_animados=3/3`, `texturas=[4, 4, 4]` mientras los tres NPC están lejos (la textura cambia, ya no hay pose fija); listo en 73 frames; pool `in_use=1, available=3`.
- Coste: 72 texturas de 128×256 por NPC (~9 MB); asumible con 3 NPC, a vigilar al escalar a muchos viandantes.

## Tercer pase (D10c): fluidez del movimiento lejano

### Diagnóstico
- El LOD antiguo de `_tick` **saltaba 2 de cada 3 frames de física** (`return` antes de `move_and_slide`). `move_and_slide()` usa el delta real de física, así que los NPC lejanos avanzaban ~30 px/s en vez de 90: efecto de cámara lenta.
- Además, la zancada pre-renderizada tenía 4 fotogramas (6 fps), insuficiente para que el ciclo se viera fluido.

### Cambios
- `npc.gd`: eliminado el salto de frames; la simulación y el movimiento corren a 60 fps también de lejos. `step_delta` desaparece y los temporizadores usan `delta`.
- `character_viewport.gd`: `walk` pasa a **8 fotogramas** por dirección (0 %, 12,5 %, …, 87,5 % del ciclo), ~12 fps de zancada. `run` deja de pre-renderizarse porque ningún NPC lo usa, así el coste total sigue en 72 texturas por NPC.

### Evidencia (D10c)
- `phaseK1_5_test_runner`: **44 passed, 0 failed**.
- `tools/verify.ps1`: **VERIFY: ALL PASS**.
- `_npc_lod_probe.tscn` con el jugador lejos:
  - `walk_frames=8`, `npcs_animados=3/3`, `texturas=[9, 8, 8]`.
  - `velocidad_far_px_s=["María=80","Carlos=89","Policía=89"] max=89` frente a `walk_speed=90` (antes ~30).
  - Pool sigue liberado: `in_use=1, available=3`; listo en 73 frames.

## Cómo validar a mano

1. `godot --path src res://scenes/main/main.tscn` (o F5).
2. Alejarse de un NPC hasta que quede fuera de la vista y volver.
3. Comprobar que reaparece caminando con su apariencia y sin textura congelada.
4. Repetir con María (bolso) y el policía (gorra/placa) para ver que el fallback conserva la variante.

## Pendiente / no verificado

- **Diseño definitivo de personajes**: aplazado por el usuario.
- **Input físico real de teclado/ratón**: las sondas usan eventos/teleport sintéticos (no verificado).
- La pre-renderización oculta el sprite del NPC durante ~1,2 s la primera vez que queda lejos (72 fotogramas); al estar fuera del radio de 680 px no debería verse, pero no se ha medido en todas las resoluciones/zooms (no verificado).
- Memoria del fallback: 72 texturas de 128×256 por NPC (~9 MB). Si se escalan los viandantes, conviene compartir caché por apariencia o reducir resolución.
