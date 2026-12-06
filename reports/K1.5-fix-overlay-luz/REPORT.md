# K1.5-fix: overlay de luz multiplicaba con `blend_mix` (pantalla negra)

Fecha: 2026-12-06
Estado: corregido en árbol de trabajo, pendiente de validación visual del usuario.

## Síntoma

El juego arrancaba (`main.tscn`) pero el mundo se veía como una pantalla negra
uniforme. Solo quedaban visibles el HUD y los textos (CanvasLayer). El menú
principal sí se veía.

## Causa raíz

`LightRenderer` crea un `Polygon2D` de 16000×16000 px que cubre la cámara con
`z_index = 3900`. El shader `light_grid.gdshader` estaba declarado con:

```glsl
render_mode unshaded, blend_mix;
...
COLOR = texture(TEXTURE, UV) * COLOR * vec4(light, light, light, 1.0);
```

Con `blend_mix` el polígono **no multiplica** la escena: la tapa con un color
opaco igual a `max(luz, ambient_min)`. `ambient_min` valía `0.15` fijo, así que
el mundo entero quedaba cubierto por un gris `0.15 × 255 ≈ 38`, de día y de
noche. La UI (CanvasLayer) se dibuja por encima y por eso seguía visible.

## Evidencia de esta ejecución

- Captura con el overlay desactivado (`DIAG_NO_LIGHT_OVERLAY=1`, temporal):
  `C:\Users\cerbe\AppData\Local\Temp\opencode\diag_nolight.png` → mundo
  completo (suelo, casa, jugador, objetos). PNG de 1.04 MB frente a 27 KB del
  negro.
- El color plano medido en las capturas negras era `(37,37,37)`, coherente con
  `ambient_min = 0.15` (`0.15 × 255 = 38`).
- `_capture_v3.gd` ya imprimía `darkness=0.105 day=0.10 night=0.50`: el velo de
  percepción no era la causa.

## Corrección

1. `src/shaders/light_grid.gdshader`
   - `render_mode unshaded, blend_mul` (multiplica el framebuffer, no lo tapa).
   - `COLOR = vec4(light, light, light, 1.0)`.
   - `light = clamp(max(light, ambient_min), 0.0, 1.0)`.
2. `src/scripts/world/day_night_cycle.gd`
   - `get_ambient_light()`: remapea la luminancia del `CanvasModulate` a
     `[0.65, 1.0]`. De día devuelve 1.0 (el overlay no oscurece nada); de noche
     0.65 para que las farolas destaquen sin dejar la pantalla negra.
3. `src/scripts/systems/light_renderer.gd`
   - En cada `_update_light()` lee `DayNightCycle.get_ambient_light()` y
     actualiza el uniform `ambient_min`. Antes quedaba fijo en 0.15.
4. `src/scripts/ui/hud_theme.gd`
   - Eliminado `load("uid://default_font")`, que no existe y generaba
     `ERROR: Invalid UID` / `Resource file not found` en cada arranque. La
     fuente por defecto la aporta el tema del motor; `font` queda nulo.
5. `src/tests/phaseG_tests.gd`
   - Nueva prueba `_test_light_overlay_multiplies()`: exige
     `render_mode unshaded, blend_mul` en el shader y comprueba el rango de
     `get_ambient_light()` (día ≥ 0.99; noche ≤ 0.7).
   - Mutación comprobada: al volver a poner `blend_mix` el test falla
     (`10 passed, 1 failed`); restaurado, `11 passed, 0 failed`.

## Verificación

- `tools/verify.ps1`: **VERIFY: ALL PASS** (incluye `phaseG_test_runner`).
- `phaseG_test_runner`: **11/0**.
- Arranque headless `main.tscn` (`--quit-after 600`): **exit 0**, sin errores de
  script ni de shader.
- Capturas renderizadas de `main.tscn`:
  - `fix_main_*.png` (hora 10): calle, interior de la casa y planta 1 con
    escalera; HUD y prompt `[E]` visibles.
  - `fix_light_8.png` (08:00): mundo visible.
  - `fix_light_12.png` (12:00): mundo visible.
  - `fix_light_22.png` (22:00): noche oscura pero legible, sin negro absoluto.
  - Película completa de `main.tscn` (`movie_fix/frame00000200.png`): mundo,
    jugador y HUD.

Todas las capturas están fuera de Git, en
`C:\Users\cerbe\AppData\Local\Temp\opencode\`.

## Pendiente / no verificado

- **HUD superior izquierdo solapado**: `HealthPanel` (HUD nuevo) se dibuja sobre
  `TitleLabel`/`ClockLabel`/`NeedsLabel` de `main.tscn`. No forma parte de esta
  corrección; se observa en las capturas y queda pendiente de decisión.
- `ERROR: Index p_frame = 2 is out of bounds` en `test_world.gd:81`
  (instantiate del jugador). Es previo, no impide el render; no se ha tocado.
- No se ha validado en el editor abierto por el usuario; la evidencia es de
  ejecución propia con Godot 4.7.2 y `--write-movie`/captura.
- R12 (oclusión tras la casa) sigue documentado como fallido. Esta corrección no
  lo reabre ni cambia el cutaway.

## Preguntas de validación (sí/no)

1. Al arrancar el juego, ¿ves el mundo isométrico (calle, casa, jugador) en
   lugar de una pantalla negra?
2. ¿El HUD se lee por encima del mundo sin que el mundo desaparezca?
3. A las 08:00 (hora inicial), ¿la escena está iluminada de día?
4. Si avanzas el tiempo a la noche (`T` hasta ~22:00), ¿sigue viéndose el
   entorno, oscuro pero no negro?
5. ¿Sigues viendo el solape de textos arriba a la izquierda (salud sobre
   título/fecha)? (Si sí, se corrige en el siguiente paso.)
