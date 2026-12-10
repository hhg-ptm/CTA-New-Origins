# K1.5-D14 — Puertas y ventanas que flotaban en el cutaway

Fecha: 2026-12-10
HEAD de partida: `8a7136e` (K1.5-D13)
Estado: cerrado y aprobado por el usuario el 2026-12-10 (5/5 sí).

## 1. Origen

La validación de D13 respondió **1 sí, 2 sí, 3 no, 4 sí, 5 sí**. La pregunta 3
era: «¿La puerta ya no flota sobre el muro cortado (se ve el hueco en el
zócalo)?». Había que localizar el defecto real, no suponerlo.

## 2. Diagnóstico (con medición, no a ojo en una sola captura)

Se regeneró la sonda `_occlusion_probe.tscn` en local y se midieron píxeles de
las capturas (`user://occlusion_*.png`):

- **El corte exterior de la puerta ya era correcto.** En `behind_north` la
  franja del zócalo mide 48 px y el hueco negro de la puerta mide 48 px en las
  mismas columnas: el hueco está alineado con la banda, no sobresale. Lo mismo
  en `bar_behind` (48 px vs 48 px). La hipótesis «la puerta de la oclusión
  sigue flotando» no se sostiene.
- **Dos sprites sí flotaban, y uno era una ventana:**
  1. **Ventana en el corte exterior.** El sprite del interactable mide
     **96 px**, el zócalo cortado ~52 px. En `behind_north` la ventana azul
     sobresalía ~30 px por encima de la banda, sobre el suelo. El informe D13
     afirmaba que «las ventanas caben en el zócalo»; la medición demuestra que
     no.
  2. **Puerta y ventanas en el recorte interior.** Dentro de la casa el shader
     funde el muro delantero a `near_alpha = 0.14`, pero `DoorInteractable` y
     `WindowInteractable` son `Sprite2D` aparte: seguían opacos sobre una pared
     casi transparente. En `occlusion_inside` la puerta marrón/verde y la
     ventana azul se veían nítidas y «flotando» sobre el muro fundido.

## 3. Cambios

| Archivo | Cambio |
|---|---|
| `src/scripts/world/interactable.gd` | Gancho base `set_cutaway_fade(alpha)` (no-op). |
| `src/scripts/world/door.gd` | `set_cutaway_fade()` escribe `self_modulate.a` del sprite. |
| `src/scripts/world/window.gd` | `set_cutaway_fade()` igual; y `set_occlusion_cut()` oculta el sprite durante la oclusión. |
| `src/scripts/world/floor_level.gd` | `CUTAWAY_NEAR_ALPHA = 0.14`; `_apply_interactable_cutaway_alpha()` aplica al sprite la misma curva que el shader; `_wall_piece_base_for()` usa la base real de la pieza (N/W a media celda; S/E en la celda vecina); `_sync_cutaway()` restaura opacidad al apagarse. |
| `src/tests/phaseK1_4_test.gd` | V3-R13: puerta fundida dentro, puerta restaurada al salir, ventana oculta al cortar y restaurada al salir. |

La ventana oculta no deja hueco visible porque su rectángulo en la textura
(105..170 de 256) queda por encima del 25 % inferior que conserva el corte; el
zócalo de ~1 m no debe mostrar una ventana a 1,2 m.

## 4. Evidencia de esta ejecución

```
phaseK1_4_test_runner : [TESTS K1.4] 141 passed, 0 failed   (antes 137)
phaseK1_5_test_runner : [TESTS K1.5]  44 passed, 0 failed
tools/verify.ps1      : VERIFY: ALL PASS (27 runners + smoke)
```

Prueba de mutación (los tests deben fallar si se quita el arreglo):

```
door.set_cutaway_fade -> no-op
window.set_occlusion_cut -> no-op
=> 139 passed, 2 failed (exit 1)
   FAIL: La ventana del edificio cortado se oculta (su sprite no cabe en el zócalo)
   FAIL: Dentro de la casa la puerta se funde con el muro delantero (no flota opaca)
```

Sonda regenerada e inspeccionada:

- `occlusion_behind_north.png`: sin ventana azul flotante; hueco de puerta
  dentro del zócalo; casa cerrada por cuatro paredes bajas.
- `occlusion_inside.png`: la puerta y las ventanas del muro delantero se ven
  translúcidas, a la par que el muro; ya no hay sprites opacos «flotando».
- `occlusion_bar_behind.png` y `occlusion_front.png`: sin regresiones visibles.

## 5. No verificado

- Caminar con teclado/ratón reales: las capturas usan teletransporte.
- Sensación de fluidez en una partida real.
- Otras puertas/ventanas con `wall_side = AUTO` (no hay ninguna en el mundo de
  prueba; el fallback es el anclaje N).

## 6. Preguntas de revalidación (sí/no)

1. Al pasar por detrás de la casa, ¿ves el hueco de la puerta dentro del
   zócalo, sin una puerta entera flotando encima?
2. ¿La ventana de esa pared ya no aparece flotando sobre el muro bajo?
3. Al entrar en la casa, ¿la puerta y las ventanas del muro delantero se
   funden con la pared en vez de quedar opacas?
4. Al salir de la casa, ¿vuelven a verse opacas con normalidad?
5. ¿Se mantiene la fluidez y el resto del cutaway (casa cerrada, jugador
   visible) como en D13?

## 7. Validación del usuario (D14 cerrado)

Respuestas: **1 sí, 2 sí, 3 sí, 4 sí, 5 sí**. Matiz en la 1: el usuario ve la
puerta **cortada a la altura del zócalo**, no un hueco vacío, y lo acepta como
correcto. D14 cierra el cutaway; no se abre D15.
