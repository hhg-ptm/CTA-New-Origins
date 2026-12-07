# K1.5-D7b — Escala de personajes y movimiento visible de NPC

Fecha: 2026-12-07
HEAD previo auditado: `0d12901`
Alcance: corregir los dos defectos reportados tras la validación visual:
personajes «enormes y solo un cilindro» y vecinos que «parecían no moverse».
No se toca el legacy K1.3d ni se reabre R12.

## Diagnóstico

- El humanoide articulado ya existía (`97a03a4`): cabeza, torso, brazos y piernas
  con `AnimationPlayer` (idle/walk/run). El problema de forma no era el modelo,
  sino el tamaño con que se dibujaba la textura.
- El `SubViewport` mide 128×256 y el cuerpo ocupa ~120 px de alto. El `Sprite2D`
  se dibujaba a escala 1.0, así que el personaje medía 120 px en pantalla y se
  percibía como un gigante, sobre todo con la cámara ampliada.
- Los NPC sí se movían, pero la escala grande y la animación sutil hacían que el
  desplazamiento se leyera mal. El policía ya tiene waypoints en `test_world.gd`.

## Cambios

### Escala y anclaje
`src/scripts/render/character_viewport.gd`
- Nueva constante `SPRITE_SCALE = 0.85`: 120 px de cuerpo → ~102 px de mundo
  (1,5 baldosas de 128×64), coherente con puertas y props.
- Se mantiene `FEET_SPRITE_OFFSET = (0, -59)`: el offset escala con el nodo, así
  que los pies siguen en el origen y la ordenación isométrica no cambia.

`src/scripts/entities/player.gd`, `src/scripts/entities/npc.gd`
- El `CharacterSprite` aplica `Vector2.ONE * CharacterViewport.SPRITE_SCALE`.

### Pruebas permanentes
`src/tests/phaseK1_5_tests.gd`
- `_test_npc_visual_node` comprueba además que el sprite NPC usa la escala de
  mundo y que el offset coincide con el anclaje de pies. Total: 31 comprobaciones.

### Sonda de movimiento
`src/tests/visual/_npc_probe.gd` + `.tscn`
- Instancia la escena real, imprime posiciones cada 3 s, waypoint actual,
  animación y rotación de la pierna; mide la caja alfa del cuerpo renderizado.
- No forma parte del juego; es una herramienta de verificación reproducible.

## Evidencia de esta ejecución

- `tools/verify.ps1`: **VERIFY: ALL PASS** (incluye `phaseK1_5_test_runner`).
- `phaseK1_5_test_runner`: **31 passed, 0 failed**.
- `res://scenes/main/main.tscn` headless (`--quit-after 600`): **exit 0**, sin
  errores ni warnings de script.
- Sonda real (`_npc_probe.tscn`, no headless):
  - Jugador: `scale=0.85`, `offset=(0,-59)`, textura 128×256.
  - Caja alfa del jugador: 44×120 → **102,0 px** de alto.
  - Caja alfa de NPC: 68×118 → **100,3 px** de alto.
  - `t=3 s`: María 177 px, Carlos 177 px, policía 177 px; `anim=walk`;
    `wp=1`; `leg_x` distinto de cero.
  - `t=6 s`: María 170 px, Carlos 236 px, policía 351 px; `wp=2`.
  - `t=9 s`: María 222 px, Carlos 187 px, policía 563 px; `wp=3`; el policía
    está en pausa de waypoint (`anim=idle`), no atascado.
- Captura: `C:\Users\cerbe\AppData\Local\Temp\opencode\k15b_npc_scale.png`.
  Se ven cuatro humanoides (jugador azul, María granate, Carlos verde y policía
  azul oscuro) sobre la calle y la plaza, con proporciones de persona.

## Revisión adversaria

- La escala no se aplica en headless al jugador porque `_ensure_viewport()` no
  se ejecuta; el test de NPC sí la cubre y el sprite headless del jugador no
  tiene textura. En la escena real la sonda confirma 0.85.
- El `AnimationPlayer` se mantiene en biblioteca `""` y pistas relativas; no
  reaparecen los errores «Animation not found».
- Las rutas siguen fuera de la casa (x 1..6, y -5..-1) y del bar (x -12..-7,
  y -5..0); la sonda recorre 9 s sin que ninguno se quede contra un muro.
- No se ha medido rendimiento con decenas de NPC ni se ha probado input real de
  teclado/ratón en esta ejecución.

## Pendiente

- **D6** (menú contextual) sigue abierto.
- **LOD/fallback 8-dir**: el pool pre-renderiza sprites, pero los NPC usan el
  viewport 3D en vivo. Activar el fallback por distancia queda para el paso LOD.
- Informe global anterior conservado en `reports/GLOBAL-2026-12-06.md`.
