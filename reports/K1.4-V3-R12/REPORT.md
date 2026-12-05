# K1.4-V3-R12 — La casa no se abre: silueta del jugador por encima

Fecha: 2026-12-05
Base: `87c6ad3` (K1.4-V3-R11)
Estado: **pendiente de validación visual del usuario**. No iniciar K1.5 antes de `OK V3`.

## Lo que señaló el usuario tras R11

«La casa sigue tapando al personaje. Incluso falla porque se ve el interior de
la casa cuando estamos fuera de ella al pasar por detrás».

R11 partía de una idea equivocada. Al pasar por detrás abría el edificio (ocultaba
la planta alta, fundía el tejado y activaba el cutaway de muros) para dejar ver al
jugador. Eso resolvía el síntoma en una celda, pero convertía la casa de la calle
en un edificio sin fachada: se veía el interior desde fuera. Además la detección
no cubría el camino real por detrás.

## Diagnóstico

Se repitieron capturas con la geometría sólida (sin recortes) en varias celdas:

| Celda | Captura | Estado de R11 | Resultado |
|---|---|---|---|
| `(3,-6)` | `r14_path_3_-6.png` | no detectaba oclusión | casa opaca, jugador **oculto** |
| `(1,-6)` | `r14_path_1_-6.png` | detectaba oclusión | casa abierta, **interior visible** |
| `(-1,-6)` | `r14_path_-1_-6.png` | detectaba oclusión | casa abierta, **interior visible** |

Dos fallos concretos:

1. **Detección incompleta.** R11 comparaba la profundidad isométrica `x+y` del
   jugador con la esquina trasera de la huella. En `(3,-6)`, `x+y = -3` no es
   menor que la esquina trasera `1+(-5) = -4`, así que el camino que recorre el
   usuario por el lado norte no se detectaba. La condición correcta es espacial:
   estar al norte (`y < min_y`) o al oeste (`x < min_x`) de la huella.
2. **Solución visual incorrecta.** Aunque ocultar la planta alta y el tejado
   descubre al jugador, también descubre la habitación: la losa superior era el
   techo de la casa vista desde la calle. No se puede abrir el edificio para
   resolver la oclusión exterior.

## Solución de R12

La casa **no se toca** desde fuera. Se mantiene opaca, con su planta alta, su
tejado y sus muros. Para no perder al personaje se dibuja una **silueta suya por
encima del edificio**, como una radiografía:

- `PlayerController` crea un `Sprite2D` copia del sprite real (`XraySprite`),
  oculto por defecto, con `z_as_relative = false` y `z_index = 3999`.
  - Queda por encima de suelos, muros y tejados (bandas `z` hasta ~2000).
  - Queda por debajo del velo de percepción (`z = 4000`), así que de noche se
    oscurece con el resto del mundo y no brilla a través de la penumbra.
- La silueta copia textura, frames, offset, escala, giro y posición visual
  (incluido el offset de la rampa) cada fotograma, y se funde en ~0,12 s.
- Solo se enciende cuando `FloorManager` detecta que un edificio se interpone:
  `InteriorZone.is_occluding_player()`.
- El recorte interior de muros y el fundido de tejado vuelven a aplicarse **solo
  cuando el jugador está dentro del edificio ocupado**, como antes de R11.

### Detección corregida (`interior_zone.gd`)

- El jugador debe estar fuera de la huella y en la cara trasera: norte
  (`celda.y < min_y`) u oeste (`celda.x < min_x`). Sur y este miran a la cámara:
  el jugador se ve delante y no se dibuja silueta.
- Su columna de pantalla `x - y` debe caer dentro del rombo de la huella, con una
  celda de margen porque las piezas de muro y el alero sobresalen del rombo
  teórico. Sin ese margen, `(6,-6)` y `(3,-9)` dejaban al jugador medio tapado
  en la esquina noreste.
- La distancia detrás se limita a la altura proyectada del edificio (192 px por
  planta, 384 px en la casa de dos plantas): más lejos, la pared ya no lo tapa.

## Cambios por archivo

### `src/scripts/entities/player.gd`

- Constantes `XRAY_ALPHA = 0.72` y `XRAY_Z = 3999`.
- `_build_xray_sprite()`, `set_xray_visible()`, `is_xray_visible()` y
  `_sync_xray_sprite()`; el sprite se sincroniza en `_process`.

### `src/scripts/world/interior_zone.gd`

- `is_occluding_player()` corregido (caras norte/oeste, columna de pantalla con
  margen y altura proyectada).
- El tejado ya no se funde por oclusión exterior: solo con el jugador dentro.
- La zona ya no se apropia del jugador por estar detrás.

### `src/scripts/world/floor_manager.gd`

- `_refresh_interior_visibility()` distingue ocupación de oclusión: la oclusión
  solo enciende la silueta; ocultar plantas y abrir muros depende únicamente de
  la ocupación real.
- El radio de cutaway exterior vuelve a 145 px; dentro sigue en 280 px.

### `src/tests/phaseK1_4_test.gd`

Diecinueve comprobaciones nuevas (110 → 129):

- Detrás de la casa en `(3,-6)`: detección, silueta, planta alta visible, tejado
  opaco y muros cerrados.
- Detrás por el lateral oeste `(1,-6)`: detección, silueta y casa cerrada.
- Esquina noreste `(6,-6)`: detección y silueta.
- Delante `(3,0)`: sin oclusión, sin silueta y muros opacos.
- Desde el este `(7,-3)`: sin silueta.
- Detrás del bar `(-11,-7)`: detección y silueta; su tejado y la casa vecina
  siguen opacos.
- Dentro de la casa `(3,-3)`: sin silueta y cutaway interior activo.

## Resultados de esta ejecución

| Comprobación | Resultado |
|---|---|
| `phaseK1_4_test_runner` | **129 aprobadas, 0 fallidas** |
| `phaseK1_3b_test_runner` | **25 aprobadas, 0 fallidas** |
| `tools/verify.ps1` | **VERIFY: ALL PASS** |
| `main.tscn` headless, 1200 fotogramas | **exit 0**, sin errores de script |

## Evidencia visual (capturas reales, fuera de Git)

En `C:\Users\cerbe\AppData\Local\Temp\opencode\`:

- `r14_path_3_-6.png` — antes: casa sólida y jugador oculto (R11 no detectaba).
- `r14_path_1_-6.png` — antes: casa abierta y **interior visible** desde fuera.
- `r15_behind_3_-6.png` — después: casa sólida y silueta del jugador sobre el
  muro; no se ve la habitación.
- `r15_behind_1_-6.png` — después, lateral oeste: silueta en el borde del tejado,
  casa cerrada.
- `r15_behind_3_-7.png` — después, más al norte: silueta sobre el muro.
- `r16_edge_6_-6.png` y `r16_edge_3_-9.png` — después, esquina noreste: la
  silueta cubre también el borde que antes quedaba medio tapado.
- `r15_front.png` — después, calle delantera: jugador normal, sin silueta, casa
  completa.
- `r15_inside.png` — después, interior: mismo recorte de muros y tejado de antes.
- `r15_bar.png` — después, detrás del bar: silueta sobre el bar; casa vecina con
  su tejado intacto.

## Limitaciones / no verificado

- La silueta es una copia translúcida del sprite (alfa 0,72), no un contorno
  dedicado. Si el usuario prefiere un contorno, un color distinto o que se vea
  sólida, es un ajuste de una constante.
- La detección es geométrica por huella: solo funciona en edificios que tengan
  una `InteriorZone` registrada con su `footprint`. Un edificio sin zona no
  enciende la silueta.
- Cubre las caras norte y oeste. Una oclusión parcial desde ángulos muy laterales
  fuera de la columna de pantalla no se detecta.
- No se ha medido el coste en GPU/CPU del usuario ni 60 FPS sostenidos. La
  comprobación recorre las zonas interiores cada fotograma y calcula la altura
  del edificio por grupo; con muchas zonas habrá que cachear la altura.
- La validación final es visual y debe hacerla el usuario; los tests headless y
  las capturas no sustituyen esa puerta.
