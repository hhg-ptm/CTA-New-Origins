# K1.5-D16 — Solo desaparece la parte de arriba

Fecha: 2026-12-10
HEAD de partida: `625a0eb` (K1.5-D15)
Estado: implementado, probado y pendiente de validación visual del usuario.

## 1. Defecto reportado

> «Se sigue viendo el interior de la casa, a parte, quiero que si solo la planta
> de arriba tapa al personaje, solo desaparezca la parte de arriba de la casa.
> Checkealo»

Hasta D15 el cutaway exterior era **todo o nada por edificio**: en cuanto la casa
se cruzaba con el jugador se ocultaban todas las plantas de arriba, el tejado y
se cortaban los muros de la planta baja al 25 %. En un edificio de dos plantas
eso sobre-reacciona: cuando el jugador está bastante atrás, sus pies quedan por
encima de los muros de la planta baja y **solo la planta alta** se cruza con su
sprite, pero se seguía desmontando también la planta baja.

## 2. Diagnóstico previo (medido, no supuesto)

Se comprobó primero **qué planta tapa de verdad** al jugador, con la geometría
real de las piezas de muro y el orden del Y-sort:

- A **1 celda detrás** de la fachada norte `(3,-6)`, los muros de la planta baja
  (su trasera, dibujada por delante del jugador) sí se cruzan con el sprite: una
  captura forzando «solo parte de arriba» mostraba al jugador **completamente
  oculto**. Ahí el corte completo es correcto.
- A **5 celdas detrás** `(0,-10)`, los pies del jugador están por encima de la
  coronación de los muros de la planta baja: solo la planta alta se cruza con su
  sprite. Ahí el corte completo sobra.

Esto descarta la interpretación «a 1 celda también basta con la parte de
arriba»: la planta baja sí tapa al personaje en ese punto.

## 3. Qué se cambió

### 3.1 Qué planta tapa, calculado con los muros reales

`FloorLevel.wall_covers_player(player, footprint)` recorre las piezas de
`WallsN`/`WallsW` del edificio y responde sí si **alguna se dibuja por delante
del jugador en el Y-sort** (su clave de orden supera los pies) y su polígono
interseca la caja del sprite (110 px de alto, 52 px de ancho). Las piezas
traseras, que se dibujan antes que el jugador, no cuentan. Cada pieza guarda su
celda (`edge_cell`) para no confundir muros de otros edificios de la misma
planta.

### 3.2 El corte empieza en la primera planta que lo tapa

`FloorManager._lowest_covering_floor()` devuelve la planta más baja cuyos muros
lo tapan de verdad. Si las paredes de la planta baja no llegan al sprite, el
corte empieza en la planta alta: **se ocultan la planta alta y su tejado y la
planta baja conserva sus cuatro paredes completas, su puerta y su ventana**. Si
ninguna pared lo tapa (solo el alero), se oculta solo la planta superior. La
apertura por proximidad de D15 sigue cortando desde la planta baja.

Se añadió un *bucket* vertical de 16 px a la firma del cutaway para que el
cambio de planta que lo tapa no espere a cruzar una celda entera mientras se
camina. La huella revelada a `PerceptionSystem` se mantiene siempre que haya
corte: el interior que queda a la vista desde arriba no se apaga por el cono.

## 4. Archivos tocados

| Archivo | Cambio |
|---|---|
| `src/scripts/render/wall_edge_renderer.gd` | Cada pieza guarda `edge_cell`. |
| `src/scripts/world/floor_level.gd` | `PLAYER_SPRITE_*`, `wall_covers_player()`, `_piece_bounds()`. |
| `src/scripts/world/floor_manager.gd` | `_occlusion_from`, `_lowest_covering_floor()`, `get_occlusion_from()`, firma con bucket vertical. |
| `src/tests/phaseK1_4_test.gd` | 9 comprobaciones nuevas: solo planta alta, planta baja intacta, ida y vuelta al corte completo. |
| `src/tests/visual/_occlusion_probe.gd` | Nueva toma `deep_north`; imprime `from=` (planta desde la que se corta). |

## 5. Evidencia de esta ejecución

```
phaseK1_4_test_runner : [TESTS K1.4] 161 passed, 0 failed   (antes 152; +9)
phaseK1_5_test_runner : [TESTS K1.5]  44 passed, 0 failed
phaseK2_1_test_runner : [TESTS K2.1]  53 passed, 0 failed
tools/verify.ps1      : VERIFY: ALL PASS (28 runners + smoke test)
```

Mutación (forzar que el corte empiece siempre en la planta baja):
`157 passed, 4 failed` con los FAIL esperados («El corte empieza en la planta
alta», «La planta baja no se corta…», «La puerta y la ventana…», «…cuenta como
conocida»). Las comprobaciones no son decorativas.

Sonda `_occlusion_probe.tscn` (1280×720):

```
front        from=0 slice=true  roof_mask=true/0.0 upper=false vis(casa)=1.00
street_east  from=0 slice=true  roof_mask=true/0.0 upper=false vis(casa)=1.00
behind_north from=0 slice=true  roof_mask=true/0.0 upper=false vis(casa)=1.00
behind_west  from=0 slice=true  roof_mask=true/0.0 upper=false vis(casa)=1.00
behind_ne    from=0 slice=true  roof_mask=true/0.0 upper=false vis(casa)=1.00
deep_north   from=1 slice=false roof_mask=true/0.0 upper=false vis(casa)=1.00
far          from=-1 slice=false roof_mask=false/1.0 upper=true vis(casa)=0.42
bar_street   from=0 slice=true  roof_mask=false/1.0 upper=true vis(bar)=1.00
bar_behind   from=0 slice=true  roof_mask=false/1.0 upper=true vis(bar)=1.00
inside       from=-1 slice=false roof_mask=false/1.0 upper=false vis(casa)=1.00
FPS: front 61.0, behind_north 60.0
```

Capturas revisadas:
- `occlusion_deep_north.png`: la casa conserva las cuatro paredes de la planta
  baja, la puerta y la ventana; encima no queda planta ni tejado; el jugador se
  ve por encima de los muros. El interior se lee desde arriba.
- `occlusion_behind_north.png` / `occlusion_front.png`: sin regresión, corte
  completo.
- `occlusion_diag_upper_only_near.png` (diagnóstico puntual): confirma que a 1
  celda detrás el jugador queda oculto por la planta baja, por eso allí el corte
  completo es correcto.

## 6. No verificado

- Input físico real de teclado/ratón (la sonda teletransporta).
- Sensación del cambio al caminar: el paso de «corte completo» a «solo parte de
  arriba» ocurre al cruzar la coronación de los muros de la planta baja; falta
  que el usuario camine y compruebe que no resulta un salto brusco.
- Edificios de 3+ plantas: la regla es general, pero solo hay casa de 2 plantas
  y bar de 1 en el mundo de prueba.
- Casas del chunk OSM: aún sin interiores (K4).

## 7. Preguntas de validación (responder sí/no)

1. ¿Se sigue viendo el interior de la casa desde fuera, como en D15?
2. Cuando estás bastante detrás de la casa y solo la planta alta se cruza con
   tu personaje, ¿desaparece solo la parte de arriba y la planta baja conserva
   sus cuatro paredes completas, con puerta y ventana?
3. ¿Pegado a la casa (a una celda) sigue funcionando el corte completo, de modo
   que el personaje se ve y no queda tapado por la casa?
4. ¿Al alejarte mucho y volver, el cambio entre «corte completo» y «solo parte
   de arriba» se siente natural y no da un salto raro?
5. ¿El bar y las casas vecinas siguen comportándose como antes (sin cortes
   cruzados entre edificios)?
