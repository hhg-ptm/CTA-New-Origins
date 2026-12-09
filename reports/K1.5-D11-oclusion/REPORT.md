# K1.5-D11 — Oclusión de edificios: agujero de pantalla alrededor del jugador

Fecha: 2026-12-09
HEAD previo: `32c2764` (K1.5-D10c)
Defecto que cierra: detrás de una casa el edificio tapaba al jugador y no se veía
ni a él ni lo que había tras la fachada.

## Diagnóstico

- La zona interior ya detectaba correctamente la oclusión (`is_occluding_player`)
  detrás de la casa, el bar y el lateral oeste, pero el edificio seguía opaco.
- El recorte anterior (`occlusion_cutaway`, fundido de paredes traseras por huella)
  se aplicaba con coordenadas `v_piece_base` desplazadas media celda fuera de la
  huella; el filtro no fundía ninguna pieza. Además fundir caras enteras dejaba
  ver el interior del edificio desde la calle, que no es lo deseado.
- El techo de la planta superior (suelo de floor 1) es lo que más tapa al jugador
  detrás de la casa, junto con muros altos y tejado, así que debía participar.

## Solución

Un **agujero suave en espacio de pantalla** (`SCREEN_UV`) centrado en el pecho
del jugador, aplicado a muros, tejado y —solo en plantas superiores— al suelo:

- `src/shaders/wall_cutaway.gdshader`: uniforms `occlusion_hole_enabled`,
  `occlusion_hole_strength`, `occlusion_hole_center`, `occlusion_hole_radius`,
  `occlusion_hole_aspect`, `occlusion_hole_near_alpha` y bloque de recorte en
  `fragment()` sobre `SCREEN_UV`, con borde suave.
- `src/shaders/ground_macro.gdshader`: mismos uniforms y bloque de agujero para
  los techos de plantas superiores.
- `src/scripts/world/floor_level.gd`: `_roof_shader_mat` propio del tejado,
  `set_occlusion_cutaway(enabled, footprint, include_ground)`,
  `apply_occlusion_hole(strength, center_uv, radius, aspect)` y
  `set_occlusion_hole_strength()`. Los uniforms se inicializan desactivados.
- `src/scripts/world/floor_manager.gd`: guarda `_occluding_zone`, activa el
  agujero en las plantas del edificio oclusor (suelo solo por encima de la
  planta activa), anima `_occlusion_hole_strength` con un fundido corto y
  recalcula el centro con `player.get_global_transform_with_canvas().origin`
  dividido por el tamaño visible del viewport. El radio se escala con el zoom
  de la cámara (`get_canvas_transform().get_scale()`), de modo que el personaje
  cabe dentro a 0.5×, 1× y 2×.
- El suelo de la calle no se agujerea (solo plantas superiores), y dentro del
  edificio manda el recorte de interiores: el agujero se cierra.

## Evidencia de esta ejecución

- `phaseK1_4_test_runner`: **132 passed, 0 failed** (bloque V3-R12 reescrito para
  el agujero; sin `is_xray_visible`).
- `phaseK1_5_test_runner`: **44 passed, 0 failed**.
- `tools/verify.ps1`: **VERIFY: ALL PASS**.
- Sonda visual `_occlusion_probe.tscn` (escena principal real, ventana 1280×720):

```
front        cell=(3, 0)   hit=false hole(wall=false roof=false upper_ground=false strength=0.00)
behind_north cell=(3, -6)  hit=true  hole(wall=true  roof=true  upper_ground=true  strength=1.00)
behind_west  cell=(-1, -3) hit=true  hole(wall=true  roof=true  upper_ground=true  strength=1.00)
behind_ne    cell=(8, -6)  hit=false hole(wall=false roof=false upper_ground=false strength=0.00)
bar_behind   cell=(-11, -8) hit=true hole(wall=true  roof=true  upper_ground=true  strength=1.00)
inside       cell=(3, -3)  occ=true  hole(wall=false roof=false upper_ground=false strength=0.00)
```

- Capturas revisadas en esta ejecución (en
  `C:\Users\cerbe\AppData\Roaming\Godot\app_userdata\CTA- New Origins\`):
  - `occlusion_behind_north.png`: el jugador se ve nítido dentro de un halo suave
    abierto en muro/tejado/techo superior; la casa no se vuelve transparente.
  - `occlusion_behind_west.png`: mismo resultado en el lateral oeste.
  - `occlusion_bar_behind.png`: el agujero se abre sobre el tejado del bar.
  - `occlusion_front.png`: fachada intacta, sin agujero.
  - `occlusion_inside.png`: interior con cutaway normal, sin agujero.
  - `occlusion_behind_north_zoom2.png` y `..._zoom05.png`: el agujero conserva el
    tamaño relativo del personaje al cambiar el zoom (0.5× y 2×).

## Correcciones colaterales detectadas al verificar

- `src/scripts/render/character_viewport.gd`: el guarda headless intentaba
  `self.texture.update(img)`, API inexistente en `ViewportTexture`; producía
  `SCRIPT ERROR` en `phaseF`. En headless no se crea textura ni escena 3D (los
  NPC ya omiten el viewport), así que el guarda solo configura el viewport y sale.
- `src/scripts/world/test_world.gd`: `_on_edge_grid_room_data_changed` declaraba
  3 argumentos y la señal emite 2; corregida la firma (eliminaba el spam de
  `ERROR` en `phaseK1_3e`).

## Pendiente / no verificado

- **Diseño definitivo de personajes**: aplazado por el usuario.
- **Input físico real de teclado/ratón**: no verificado.
- Sensación del agujero caminando en tiempo real (no solo teleport de sonda):
  requiere la validación visual del usuario.
