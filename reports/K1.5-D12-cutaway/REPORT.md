# K1.5-D12 — Cutaway de edificios estilo Project Zomboid

Fecha: 2026-12-09
HEAD de partida: `d23d3ea` (K1.5-D11, ocultación total)
Estado: **CASI CONSEGUIDO** (2026-12-09). El usuario aceptó la base y pidió
dejarla así por ahora: «hay que matizarlo y mejorarlo». No se hacen más cambios
en esta puerta hasta elegir la siguiente tarea. Matices pendientes: puertas y
ventanas que puedan quedar flotando sobre el zócalo cortado, altura exacta del
corte (`OCCLUSION_CUT_OFFSET = 12`) y acabado del borde del tejado.

## 1. Objetivo y decisión

El usuario rechazó K1.5-D11 («la casa desaparece y solo se ve suelo») con este
encargo:

> «Se tiene que ver donde estaba la casa. Busca cómo se hace en Project Zomboid
> y aplícalo. Ahora mismo desaparece la casa y solo se ve suelo. Detrás de la
> tienes que saber que estás detrás de ella, ahora solo desaparece y no parece
> que allí había una casa.»

Se abandona la ocultación total (muros + tejado + suelo + muebles) y se adopta
el patrón de Project Zomboid: **no borrar el edificio, sino cortarlo por la
altura del jugador**. La casa sigue siendo reconocible y el personaje aparece
detrás.

## 2. Diseño aplicado

Al quedar el jugador detrás de una casa o del bar (`InteriorZone.is_occluding_player`):

1. **Tejado fuera.** El material del tejado oculta por completo la huella del
   edificio (con una celda de margen para el alero y el `texture_origin`).
2. **Plantas superiores ocultas.** Solo las del edificio que ocluye. La losa de
   la planta alta está en una banda `z` más alta y taparía al jugador aunque se
   cortaran los muros de la planta baja. Para el bar (una planta) se comprueba
   que el edificio continúe arriba y no se toca la casa vecina.
3. **Muros cortados.** En el `wall_cutaway.gdshader` se descarta el píxel si
   `v_world_pos.y < slice_cut_y` dentro de la huella ampliada una celda.
   `slice_cut_y = pies del jugador + 12 px`: deja un zócalo visible y no tapa al
   personaje. El corte es duro (alfa 0), sin fundido.
4. **Suelo, escaleras y muebles intactos.** Se elimina la máscara del suelo y la
   sustitución del suelo interior por material de calle. Son la referencia
   visual de que allí había una casa.

### Causa raíz del primer intento

La primera versión del corte decidía la celda solo con `v_world_pos`. Una pieza
de muro se extruye ~208 px hacia arriba, así que los píxeles de su parte alta
caen en celdas al norte/oeste de la huella: el corte no eliminaba justo lo que
tapaba al jugador y solo se le veían las piernas. La solución es probar también
`v_piece_base` (la base de la pieza) y ocultar si cualquiera de las dos celdas
cae en la huella ampliada.

## 3. Archivos tocados

| Archivo | Cambio |
|---|---|
| `src/shaders/wall_cutaway.gdshader` | Uniforms `slice_*` y corte horizontal con comprobación de píxel y base de pieza. La máscara de ocultación queda para el tejado. |
| `src/shaders/ground_macro.gdshader` | Se retira el bloque de ocultación del suelo (ya no se oculta). |
| `src/scripts/world/floor_level.gd` | `set_occlusion_mask(enabled, footprint, cut_y)`, `update_occlusion_cut()`, parámetros separados de tejado y muro; se borran sustitución de suelo y ocultación de contenido. |
| `src/scripts/world/floor_manager.gd` | Plantas superiores ocultas solo del oclusor; `_occlusion_cut_y()` y actualización del corte por frame; constante `OCCLUSION_CUT_OFFSET = 12.0`. |
| `src/tests/phaseK1_4_test.gd` | Bloque V3-R12 reescrito para el cutaway (14 comprobaciones nuevas). |
| `src/tests/visual/_occlusion_probe.gd` | Informa del corte y la visibilidad de la planta alta; `reset_smoothing()` tras el teletransporte. |

No se toca el legacy K1.3d (`walls_layer`, tecla 7), que sigue disponible para
comparar.

## 4. Evidencia generada en esta ejecución

### Tests

```
phaseK1_4_test_runner : [TESTS K1.4] 134 passed, 0 failed
phaseK1_5_test_runner : [TESTS K1.5] 44 passed, 0 failed
tools/verify.ps1      : VERIFY: ALL PASS (27 runners + smoke test del menú)
escaneo SCRIPT ERROR  : 0 / 27 runners
```

Comprobaciones V3-R12 (todas en verde):

- detrás de la casa: `slice_enabled=true` y `slice_cut_y = pies + 12`;
- el tejado de la casa se oculta sobre su huella;
- la planta alta se oculta (suelo y `YSortRoot`) y el suelo de la planta baja se
  conserva (misma baldosa antes y después, sin sustitución por calle);
- delante de la fachada: sin corte, tejado y planta alta de vuelta;
- desde el este: sin corte;
- detrás del bar: corte activo, su tejado oculto y la casa vecina intacta;
- dentro de la casa: cutaway interior de siempre, corte exterior apagado.

### Sonda visual

Capturas en `C:\Users\cerbe\AppData\Roaming\Godot\app_userdata\CTA- New Origins\`:

| Captura | Resultado observado |
|---|---|
| `occlusion_behind_north.png` | Jugador entero detrás; suelo de madera, escalera y zócalo visibles; sin tejado ni planta alta. |
| `occlusion_behind_west.png` | Igual por el lateral oeste. |
| `occlusion_bar_behind.png` | Bar abierto con suelo y cajas; tejado rojo de la casa vecina intacto. |
| `occlusion_front.png` | Fachada completa con tejado; sin corte. |
| `occlusion_inside.png` | Interior normal con el cutaway de siempre. |
| `occlusion_behind_ne.png` | Sin corte desde el noreste. |

FPS de la sonda (2 s por medida): `front = 49–63`, `behind_north = 41–58`.
El uniform del corte se escribe una vez por frame; no hay recompilación de
material ni recálculo de huella.

## 5. No verificado

- Sensación real de lag caminando con teclado/ratón (la sonda no lo reproduce).
- Input físico real: las capturas usan teletransporte.
- Sprites de puerta/ventana dentro de la zona cortada: no usan el shader de
  corte; en las capturas revisadas no se aprecia problema, pero queda a vigilar.
- Diseño definitivo de personajes: aplazado por el usuario.

## 6. Preguntas de validación

1. ¿Al pasar por detrás de la casa (norte) sigues viendo que allí había una casa
   (suelo, escalera, muros), en vez de solo suelo?
2. ¿El personaje se ve entero detrás de la casa y del bar, sin quedar tapado?
3. ¿El corte de los muros y la desaparición del tejado se ven como un corte
   limpio (estilo Project Zomboid) y no como un desvanecido o un agujero?
4. ¿Funciona igual por el lateral oeste y detrás del bar, sin afectar a la casa
   vecina?
5. ¿Al caminar alrededor notas fluidez (sin el tirón anterior) y el interior de
   la casa sigue funcionando al entrar?
