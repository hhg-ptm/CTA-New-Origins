# K1.5-D13 — Matizar el cutaway: plano horizontal real y puertas

Fecha: 2026-12-09
HEAD de partida: `3bb21ae` (D12 marcado como casi conseguido)
Estado: implementado, probado y pendiente de validación visual del usuario.

## 1. Objetivo

D12 dejó el cutaway «casi conseguido». Al revisar las capturas se vieron dos
defectos concretos:

1. **Las paredes lejanas desaparecían.** El corte se hacía con una línea
   horizontal de pantalla (`slice_cut_y = pies del jugador + 12`). Como las
   paredes del fondo están más arriba en pantalla, todo su alto quedaba por
   encima de esa línea: la casa se veía abierta por el norte/oeste, como una
   caja de dos paredes, no como una habitación.
2. **La puerta flotaba.** El sprite de `DoorInteractable` mide ~96 px de alto y
   no pasaba por el shader; sobresalía del zócalo cortado y se veía una puerta
   entera apoyada sobre el muro bajo.

## 2. Qué se cambió

### 2.1 Corte por altura real (UV), no por línea de pantalla

`wall_cutaway.gdshader` tiene ahora dos modos:

- `slice_height_mode = true`: conserva la fracción inferior de la **textura**
  del muro (`slice_keep_frac = 0.25`). Todas las caras se cortan a la misma
  altura física, como un plano horizontal a ~1 m del suelo. Es el modo de las
  piezas de arista (`Polygon2D`, UV 0..1).
- `slice_height_mode = false`: conserva el corte por línea de pantalla, solo
  para el `TileMapLayer` legacy, cuyas UV son de atlas y no 0..1. Así la tecla 7
  (modo legacy) no pierde el comportamiento anterior.

La decisión de cortar se toma por la **base de la pieza** (`v_piece_base`), no
por la celda del píxel: un muro de un edificio vecino cuyo tramo alto invada la
huella no debe cortarse.

### 2.2 Material propio para las aristas

El material del `TileMapLayer` y el de las piezas de arista ya no son la misma
instancia: se necesita distinto modo de corte. `FloorLevel` crea
`_edge_wall_shader_mat` como duplicado y sincroniza todos los parámetros
(cutaway interior, escalera, jugador, oclusión) con `_set_wall_shader_param()`.
Ambos materiales siguen compartiendo el mismo `Shader`.

### 2.3 Puertas ocultas durante el corte

`DoorInteractable.set_occlusion_cut(active)` oculta su `Sprite2D` mientras el
edificio está cortado; la pieza de muro ya dibuja el hueco. Al salir del corte
la puerta vuelve. Las ventanas se dejan visibles: su sprite cabe dentro del
zócalo y aporta detalle sin flotar.

## 3. Archivos tocados

| Archivo | Cambio |
|---|---|
| `src/shaders/wall_cutaway.gdshader` | Modos `slice_height_mode` / `slice_keep_frac`; corte por UV con la base de la pieza. |
| `src/scripts/world/floor_level.gd` | `WALL_CUT_KEEP_FRACTION`, material de aristas duplicado, sincronización de parámetros, ocultación de puertas. |
| `src/scripts/world/door.gd` | `set_occlusion_cut()`. |
| `src/scripts/world/interactable.gd` | Gancho base `set_occlusion_cut()` (no-op). |
| `src/tests/phaseK1_4_test.gd` | V3-R12 actualizado: plano horizontal, legacy, puerta oculta/restaurada, materiales. |
| `src/tests/visual/_occlusion_probe.gd` | Informa `height_mode` y `keep` en vez de `cut`. |

## 4. Evidencia de esta ejecución

```
phaseK1_4_test_runner : [TESTS K1.4] 137 passed, 0 failed
phaseK1_5_test_runner : [TESTS K1.5]  44 passed, 0 failed
tools/verify.ps1      : VERIFY: ALL PASS (27 runners + smoke test)
escaneo SCRIPT ERROR  : 0 / 27 runners
```

Comprobaciones nuevas de V3-R12:

- detrás de la casa: `slice_enabled=true`, `slice_height_mode=true`,
  `slice_keep_frac=0.25`;
- el legacy conserva `slice_height_mode=false` y su `slice_cut_y` ligado a los
  pies;
- la puerta de la casa se oculta durante el corte y reaparece delante;
- la arista usa el mismo shader que el legacy pero en modo altura.

Sonda `_occlusion_probe.tscn` (1280×720):

```
front        slice=false  height_mode=true keep=0.25  roof_mask=false  upper=true
behind_north slice=true   height_mode=true keep=0.25  roof_mask=true/0.0 upper=false
behind_west  slice=true   height_mode=true keep=0.25  roof_mask=true/0.0 upper=false
behind_ne    slice=false  (no tapado)
bar_behind   slice=true   height_mode=true keep=0.25  roof_mask=false upper=true
inside       slice=false  cutaway interior normal
FPS: front 57–58, behind_north 58
```

Capturas revisadas (`C:\Users\cerbe\AppData\Roaming\Godot\app_userdata\CTA- New Origins\`):

- `occlusion_behind_north.png`: casa cerrada por las cuatro paredes bajas, suelo
  de madera, escalera, muebles y ventana; puerta ya no flota; jugador entero.
- `occlusion_behind_west.png`: mismo resultado desde el lateral oeste.
- `occlusion_bar_behind.png`: bar cerrado con mesas y sillas; casa vecina con su
  tejado rojo intacto.
- `occlusion_front.png`: fachada entera, sin corte.
- `occlusion_inside.png`: interior con el cutaway de siempre.
- `occlusion_behind_ne.png`: sin corte (el jugador no queda tapado).

## 5. No verificado

- Caminar de verdad con teclado/ratón: las capturas usan teletransporte.
- Sensación de lag en tiempo real (la sonda da 57–58 FPS estables).
- Puertas y ventanas de otros edificios con el jugador pegado al muro: no hay
  captura específica; la lógica usa la huella de la zona.

## 6. Preguntas de validación

1. ¿Al pasar por detrás de la casa la ves cerrada por las cuatro paredes bajas,
   con su suelo, escalera y muebles, en vez de paredes que desaparecen?
2. ¿El personaje se ve entero detrás de la casa y del bar, sin que el zócalo le
   tape más que los pies como mucho?
3. ¿La puerta ya no flota sobre el muro cortado (se ve el hueco en el zócalo)?
4. ¿Funciona igual desde el lateral oeste y detrás del bar, sin afectar a la
   casa vecina?
5. ¿Notas la misma fluidez que antes y el interior de la casa sigue funcionando
   al entrar?
