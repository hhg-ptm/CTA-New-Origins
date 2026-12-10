# K1.5-D17 — El interior ya no se ve desde fuera

Fecha: 2026-12-10
HEAD de partida: `30eff41` (K1.5-D16)
Estado: implementado, probado; pendiente de validación visual del usuario.

## 1. Defecto reportado

> «Vale, pero se sigue viendo el interior de la casa, por favor que no se vea.»

D15 se había construido sobre una lectura equivocada de un mensaje anterior: se
entendió «se sigue viendo el interior» como algo deseable y se añadió una
apertura del edificio **por proximidad desde cualquier cara**, con revelación de
la huella en `PerceptionSystem`. En la práctica eso hacía que, desde la acera y
sin que la casa tapara al jugador, la fachada se cortase y se viera la sala.
El usuario quiere lo contrario: **el interior no se muestra desde fuera**.

## 2. Qué se ha cambiado

### 2.1 Fuera se acabó la apertura por proximidad (D15 retirada)

- `InteriorZone.is_revealable()` y `NEAR_REVEAL_CELLS` desaparecen.
- `FloorManager` solo considera oclusor a un edificio si
  `is_occluding_player()`: el jugador está **detrás** (norte/oeste), dentro de
  la columna de pantalla del rombo y a una profundidad que las paredes alcanzan.
- `get_reveal_footprint()` devuelve únicamente la huella del edificio
  **ocupado**. Desde fuera no se marca ninguna celda interior como visible, así
  que el mobiliario no se ilumina ni se «conoce» desde la calle.

Con esto, delante de la fachada, desde el este, desde la acera del bar o lejos,
la casa y el bar se ven cerrados: sin corte, con tejado, con planta alta, puerta
y ventanas.

### 2.2 Cuando solo tapa la planta alta, la casa se cierra con su tejado

Con D16, si solo la planta alta se cruza con el sprite, se ocultaban sus muros
pero quedaba a la vista la losa superior: se veían el suelo de madera, la
escalera y los muebles de la planta baja. La primera prueba (conservar la losa)
seguía dejando un agujero visible: **el hueco de la escalera** en la losa.

Solución final: `FloorLevel.set_roof_cap(true)` baja el tejado de la primera
planta oculta (`roof_layer.position.y = 0`, es decir, a la coronación de la
planta de abajo) y desactiva su máscara de oclusión. El resultado visual es una
casa de una planta con su tejado de tejas, cerrada, y el jugador de pie detrás
por encima del alero. El tejado recupera su altura en cuanto el corte cambia.

## 3. Archivos tocados

| Archivo | Cambio |
|---|---|
| `src/scripts/world/interior_zone.gd` | Fuera `is_revealable()` y `NEAR_REVEAL_CELLS`; solo la oclusión abre el edificio. |
| `src/scripts/world/floor_manager.gd` | Oclusor solo por `is_occluding_player()`; sin revelación desde fuera; `roof_cap` en la primera planta oculta. |
| `src/scripts/world/floor_level.gd` | `set_roof_cap()`: baja/sube el tejado de la planta. |
| `src/tests/phaseK1_4_test.gd` | Bloque V3-R12 reescrito: casa cerrada desde la calle/este/lejos, techo con tejado en el corte superior, interior no revelado. |
| `src/tests/visual/_occlusion_probe.gd` | Sin `near=`; nuevas tomas `deep_mid` y `deep_far`; imprime `slab` y `upper_ysort`. |

## 4. Evidencia de esta ejecución

```
phaseK1_4_test_runner : [TESTS K1.4] 162 passed, 0 failed
phaseK1_5_test_runner : [TESTS K1.5]  44 passed, 0 failed
phaseK2_1_test_runner : [TESTS K2.1]  53 passed, 0 failed
```

Mutaciones (se restauró el árbol después de cada una):

```
roof_cap = false ................ 161 passed, 1 failed
  FAIL: El tejado de la planta alta baja al techo de la baja y cierra la casa
revelar la huella del oclusor ... 161 passed, 1 failed
  FAIL: El interior de la planta baja no se revela desde fuera
```

Sonda `_occlusion_probe.tscn` (1280×720):

```
front       slice=false roof_mask=false/1.0 slab=true  upper_ysort=true  from=-1 vis(casa)=0.00
street_east slice=false roof_mask=false/1.0 slab=true  upper_ysort=true  from=-1 vis(casa)=0.00
deep_north  slice=false roof_mask=false/1.0 slab=false upper_ysort=false from=1  vis(casa)=0.00
deep_far    slice=false roof_mask=false/1.0 slab=false upper_ysort=false from=1  vis(casa)=0.00
behind_north slice=true roof_mask=true/0.0  slab=false upper_ysort=false from=0  vis(casa)=0.00
bar_street  slice=false roof_mask=false/1.0 slab=true  upper_ysort=true  from=-1 vis(bar)=0.00
bar_behind  slice=true  roof_mask=false/1.0 slab=true  upper_ysort=true  from=0  vis(bar)=0.00
inside      slice=false roof_mask=false/1.0 slab=false upper_ysort=false from=-1 vis(casa)=1.00
FPS: front 59.9, behind_north 58.8
```

Capturas revisadas:

- `occlusion_front.png`: casa de dos plantas cerrada, puerta y ventanas, sin
  interior; `[E] Abrir puerta`.
- `occlusion_bar_street.png`: bar cerrado con tejado, sin interior; la casa
  vecina intacta.
- `occlusion_deep_north.png` / `occlusion_deep_far.png`: solo desaparece la
  parte de arriba; la planta baja conserva sus cuatro paredes y queda cubierta
  por el tejado de tejas; el jugador se ve entero detrás.
- `occlusion_behind_north.png`: caso pegado a la casa (ver límite conocido).

## 5. Límite conocido (no resuelto)

Cuando el jugador está **a una celda detrás** de la casa, el muro de la planta
baja es lo que lo tapa. Ahí hay una incompatibilidad geométrica: el techo que
ocultaría el interior (a 192 px) también tapa el sprite del jugador, porque su
cuerpo cae dentro de la banda de pantalla del techo. Hoy se mantiene el corte de
D13 (muros al 25 %, jugador visible, interior expuesto). Las salidas posibles
son: (a) dejarlo así, (b) dibujar al personaje por encima del edificio cuando
queda detrás, o (c) abrir un hueco duro en el techo justo sobre el jugador.
Decisión pendiente del usuario.

## 6. No verificado

- Input físico real de teclado/ratón (la sonda teletransporta).
- Transición caminando entre «corte» y «tejado bajado»: la firma ya incluye un
  *bucket* vertical de 16 px, pero falta verlo en movimiento.
- Edificios de 3+ plantas (la regla es general; en el mundo de prueba solo hay
  casa de 2 y bar de 1).
- Casas del chunk OSM: aún sin interiores (K4).

## 7. Preguntas de validación (responder sí/no)

1. Desde la acera, delante de la casa y desde el este, ¿la casa se ve cerrada y
   ya no se ve su interior?
2. Desde la calle del bar, ¿el bar se ve cerrado y sin interior?
3. Cuando solo la planta de arriba tapa al personaje, ¿desaparece solo la parte
   de arriba y la planta baja queda cerrada con un tejado, sin ver la sala?
4. Al volver a acercarte, ¿la casa recupera su altura y su tejado sin saltos
   raros?
5. Pegado a la casa (a una celda detrás) sí se abre la planta baja para no
   taparte. ¿Te vale así, o prefieres que el personaje se dibuje por encima del
   edificio para no abrirla nunca?
