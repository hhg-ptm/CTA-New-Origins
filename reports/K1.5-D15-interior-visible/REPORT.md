# K1.5-D15 — Ver el interior desde fuera sin entrar

Fecha: 2026-12-10
HEAD de partida: `8a7136e` (K1.5-D13); rebasado sobre `1ea7611` (K2.1b)
Estado: implementado, probado y pendiente de validación visual del usuario.

> Nota: el identificador D14 ya lo ocupa el fundido de puertas/ventanas con el
> cutaway (`reports/K1.5-D14-cutaway-puertas/`). Este matiz del interior visible
> se numera D15 para no mezclar ambas tareas.

## 1. Defecto reportado

El usuario validó la base de D13 («ahora sí se acerca más a lo que te pedía»),
pero señaló que **el interior no se percibe desde fuera**:

> «el interior no se puede ver. Solo cuando el personaje ve las cosas aparecen
> en pantalla. Si no he entrado a una casa, no sé lo que hay dentro de esta».

D13 solo abría el cutaway cuando el edificio **tapaba** al jugador, y
`is_occluding_player()` limitaba eso a las caras norte/oeste. Delante de la
fachada o desde el este la casa seguía opaca con su tejado y su planta alta:
había que entrar para conocer el interior. Además, las celdas interiores
quedaban fuera del cono de visión (los muros bloquean `has_edge_line_of_sight`),
así que el velo de percepción las trataba como desconocidas/memoria y el
contenido dependía de «que el personaje lo mire».

## 2. Qué se cambió

### 2.1 Apertura por proximidad, desde cualquier cara

`InteriorZone` incorpora `is_revealable(player)` con
`NEAR_REVEAL_CELLS = 2.5`: si el jugador está fuera de la huella pero a menos de
2,5 celdas de su borde, el edificio se abre en corte aunque no tape al jugador.
`FloorManager` usa ahora:

```gdscript
if zone.is_occluding_player(_player) or zone.is_revealable(_player):
    occluding = zone
```

Se conserva todo el comportamiento de D13 (tejado fuera sobre la huella, plantas
superiores ocultas, muros cortados al 25 % inferior) y el de D14 (puertas y
ventanas se ocultan durante el corte porque sus sprites no caben en el zócalo).
La diferencia es que ahora ocurre también desde la fachada y los laterales, sin
necesidad de entrar.

### 2.2 El interior cuenta como conocido para la percepción

`FloorManager` expone `get_reveal_footprint()`: la huella del edificio ocupado o
del que se muestra en corte. `PerceptionSystem._apply_reveal_footprint()` marca
esas celdas como `_visible_now`/`_last_seen`, de modo que su máscara de visión no
las apaga. Así el mobiliario y el suelo se leen desde fuera aunque las paredes
bloqueen la línea de visión, que es lo que producía el efecto «solo aparece
cuando el personaje ve las cosas».

La máscara de percepción solo recibe la huella del edificio activo: no se
revelan casas lejanas ni edificios vecinos.

## 3. Archivos tocados

| Archivo | Cambio |
|---|---|
| `src/scripts/world/interior_zone.gd` | `NEAR_REVEAL_CELLS` + `is_revealable()`. |
| `src/scripts/world/floor_manager.gd` | Elige el edificio cercano; `_occupied_zone`; `get_reveal_footprint()`. |
| `src/scripts/systems/perception_system.gd` | `_apply_reveal_footprint()`: el interior en corte no se oscurece por FOV/memoria. |
| `src/tests/phaseK1_4_test.gd` | V3-R12: apertura delante/este, cierre al alejarse, bar desde la calle y visión del interior. |
| `src/tests/visual/_occlusion_probe.gd` | Nuevas tomas `street_east`, `far`, `bar_street`; informa `near=` y visibilidad del interior. |

## 4. Evidencia de esta ejecución

```
phaseK1_4_test_runner : [TESTS K1.4] 152 passed, 0 failed   (antes 137; +15)
phaseK1_5_test_runner : [TESTS K1.5]  44 passed, 0 failed
tools/verify.ps1      : VERIFY: ALL PASS (27 runners + smoke test)
escaneo SCRIPT ERROR  : 0 / 27 runners
```

Sonda `_occlusion_probe.tscn` (1280×720):

```
front        near=true  slice=true  roof_mask=true/0.0  upper=false  vis(casa)=1.00
street_east  near=true  slice=true  roof_mask=true/0.0  upper=false  vis(casa)=1.00
behind_north near=true  slice=true  roof_mask=true/0.0  upper=false  vis(casa)=1.00
behind_west  near=true  slice=true  roof_mask=true/0.0  upper=false  vis(casa)=1.00
behind_ne    near=true  slice=true  roof_mask=true/0.0  upper=false  vis(casa)=1.00
far          near=false slice=false roof_mask=false/1.0 upper=true   vis(casa)=0.42
bar_street   near=true  slice=true  roof_mask=false/1.0 upper=true   vis(bar)=1.00
bar_behind   near=true  slice=true  roof_mask=false/1.0 upper=true   vis(bar)=1.00
inside       occ=true   slice=false roof_mask=false/1.0 upper=false  vis(casa)=1.00
FPS: front 60.9, behind_north 60.0
```

- `far`: al alejarse, el corte se cierra, vuelven tejado y planta alta y la
  visibilidad interior baja a memoria (`0.42`).
- `bar_street`: desde la calle se ve el interior del bar; el tejado y la planta
  alta de la casa vecina siguen intactos (`roof_mask=false`).

Capturas revisadas:
- `occlusion_front.png`: fachada abierta en corte; se ven suelo, escalera,
  muebles y ventana con el jugador delante.
- `occlusion_street_east.png`: lo mismo desde el lateral este.
- `occlusion_behind_north.png` / `occlusion_behind_west.png`: sin regresión.
- `occlusion_bar_street.png`: interior del bar con mesas, sillas y nevera; casa
  vecina con teja roja intacta.
- `occlusion_far.png`: sin corte al alejarse (la casa queda fuera de encuadre).

## 5. No verificado

- Input físico real de teclado/ratón: las capturas usan teletransporte.
- Sensación de lag caminando en tiempo real (sonda: 60 FPS estables).
- Estética del corte frontal en movimiento continuo: conviene que el usuario
  rodee la casa caminando y confirme que la apertura/cierre no distrae.
- **Casas del chunk OSM**: hoy `ChunkStreamer` solo pinta suelo y muros de
  calle; esas casas aún no tienen interior generado (K4), así que no hay nada
  que revelar en ellas. La mejora aplica a la casa y al bar de prueba.

## 6. Preguntas de validación (responder sí/no)

1. ¿Ves el interior de la casa (suelo, escalera, muebles, ventana) desde la
   calle, delante de la fachada, sin haber entrado?
2. ¿También se ve desde el lateral este y desde detrás, y la casa sigue
   leyéndose cerrada por sus cuatro paredes bajas?
3. ¿Al alejarte de la casa vuelve a verse entera, con tejado y planta alta, sin
   que el corte quede encendido?
4. ¿Desde la calle se ve el interior del bar sin afectar al tejado ni a la
   planta alta de la casa vecina?
5. ¿El mobiliario se mantiene visible aunque el personaje no lo esté mirando
   directamente (no aparece y desaparece con el cono de visión)?
