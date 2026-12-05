# K1.4-V3-R11 — El edificio deja de tapar al personaje por detrás

Fecha: 2026-12-05
Base: `28ef7b6` (K1.4-V3-R10)
Estado: **sustituido por R12** (`reports/K1.4-V3-R12/REPORT.md`). El recorte del
edificio desde fuera revelaba el interior de la casa y su detección no cubría el
camino real por detrás; R12 mantiene la casa opaca y dibuja una silueta del
jugador por encima.

## Observación del usuario que origina R11

«Al pasar por detrás de la casa esta tapa al personaje».

No es un efecto que corresponda a K1.5 (iluminación): entra dentro de V3, que incluye
transparencia de muros y ocultación de tejados. Se corrige ahora.

## Causa

La captura de diagnóstico `r13_behind_base.png` mostraba al jugador totalmente oculto
al norte de la casa. Para aislar el culpable se repitieron las capturas ocultando
primero el tejado y después también los muros:

| Captura | Tejado | Muros | Resultado |
|---|---|---|---|
| `r13_behind_base.png` | visible | visibles | jugador oculto |
| `r13_behind_noroof.png` | oculto | visibles | jugador oculto |
| `r13_behind_nowalls_noroof.png` | oculto | ocultos | **jugador oculto** |

Con muros y tejado apagados el jugador seguía sin verse. La causa es la **losa de
suelo de la planta 1**: vive en la banda `z` de su planta (`999/1000`) y se dibuja
por encima del jugador de planta 0 (`z≈0`) cuando su proyección isométrica cae
sobre él. Ocultar solo paredes y tejado no basta.

Por eso la solución reutiliza el mismo recorte que ya se aplica al entrar en la
planta baja: se oculta la planta superior del edificio que se interpone, se funde
su tejado y se activa el cutaway de los muros cercanos. No se cambia el `z` del
jugador: dibujarlo por encima de la casa lo haría parecer flotar sobre el tejado.

## Cambios

### `interior_zone.gd`

- Nuevo `is_occluding_player(player)`: detecta que el jugador está fuera de la
  huella pero el edificio se interpone entre la cámara y él.
  - Profundidad isométrica: `celda.x + celda.y` menor que la esquina trasera de
    la huella (jugador detrás).
  - Columna de pantalla: `celda.x - celda.y` dentro del ancho del rombo de la
    huella.
  - Altura: la distancia detrás no supera la altura proyectada del edificio
    (una planta = 192 px = 6 celdas de profundidad). Así no se recorta un
    edificio lejano que ya no tapa nada.
- `_total_building_height_px()` cuenta las plantas que comparten huella: la casa
  de prueba son 2 (384 px); el bar, 1 (192 px).
- `_physics_process()` adquiere al jugador también cuando está detrás, no solo
  cuando solapa el `Area2D` del edificio.
- `_update_roof_for_player()` funde el tejado también cuando el jugador está
  detrás. Al volver a la calle delantera el tejado recupera su opacidad.

### `floor_manager.gd`

- `_refresh_interior_visibility()` distingue **ocupado** (dentro) de **opuesto**
  (detrás). Usa una zona de referencia para las dos situaciones:
  - Oculta las plantas por encima de la activa si el edificio continúa arriba.
  - Activa el cutaway de muros de la planta activa.
  - Fuera y delante de la fachada no se recorta nada: se mantiene la decisión de
    R6 de no fundir paredes en la calle.
- La firma del estado incluye la oclusión, de modo que entrar/salir de la zona
  de oclusión reevalúa la visibilidad.
- El radio de cutaway exterior es 280 px (igual que dentro) cuando el edificio
  tapa al jugador; 145 px en el resto de la calle.

### Pruebas (`phaseK1_4_test.gd`)

Once comprobaciones nuevas:

- Detrás de la casa: la zona detecta la oclusión.
- Detrás de la casa: se oculta la planta superior que tapaba al jugador.
- Detrás de la casa: se recorta el tejado.
- Detrás de la casa: se activa el cutaway de muros.
- Delante de la fachada: no se detecta oclusión.
- Delante de la fachada: la planta superior vuelve a verse.
- Delante de la fachada: el tejado vuelve a ser opaco.
- Delante de la fachada: los muros vuelven a estar opacos.
- Detrás del bar: su zona detecta la oclusión.
- Detrás del bar: se recorta su tejado.
- El recorte del bar no oculta la casa vecina.

### Captura (`_capture_v3.gd`)

- Se añade al registro la posición del jugador, la de la cámara y el padre de la
  cámara. Sirve para distinguir un fallo de encuadre de un fallo de oclusión.

## Resultados de esta ejecución

| Comprobación | Resultado |
|---|---|
| `phaseK1_4_test_runner` | **121 aprobadas, 0 fallidas** (antes 110) |
| `phaseK1_3b_test_runner` | **25 aprobadas, 0 fallidas** |
| `tools/verify.ps1` | **VERIFY: ALL PASS** |
| `main.tscn` headless, 1200 fotogramas | **exit 0**, sin errores de script |

## Evidencia visual (capturas reales, fuera de Git)

Guardadas en `C:\Users\cerbe\AppData\Local\Temp\opencode\`:

- `r13_behind_base.png` — antes: jugador oculto detrás de la casa.
- `r13_behind_noroof.png` — antes, sin tejado: sigue oculto por los muros.
- `r13_behind_nowalls_noroof.png` — antes, sin muros ni tejado: sigue oculto por
  la losa de la planta superior. Diagnóstico de la causa.
- `r13_fix_behind.png` — después: jugador visible detrás de la casa; planta
  superior y tejado recortados; muros cercanos translúcidos.
- `r13_fix_front.png` — después, en la calle delantera: casa completa, tejado y
  planta superior intactos.
- `r13_fix_inside.png` — después, dentro de la planta baja: mismo recorte de
  antes, sin regresión.
- `r13_fix_bar_behind2.png` — después, detrás del bar: bar recortado y jugador
  visible; la casa vecina conserva su tejado.

Los registros de las capturas confirman el estado: detrás de la casa
`f1_ground=false f1_ysort=false f1_roof_a=0.00`; en la calle delantera
`f1_ground=true f1_ysort=true f1_roof_a=1.00`.

## Limitaciones / no verificado

- El recorte es binario: la planta superior y el tejado se ocultan, no se funden
  progresivamente al cruzar la esquina. Es coherente con el recorte que ya se
  aplica al entrar en la planta baja, pero puede notarse como cambio brusco.
- Solo cubre la parte trasera (profundidad isométrica menor) y dentro de la
  altura proyectada del edificio. Desde un lateral extremo fuera de esa columna
  el edificio no se recorta.
- No se ha medido el coste en la GPU/PC del usuario ni 60 FPS sostenidos. La
  comprobación de oclusión recorre las zonas interiores; con muchas zonas habrá
  que cachear la altura del edificio y evitar el recorrido por fotograma.
- La validación final es visual y debe hacerla el usuario; los tests headless y
  las capturas no sustituyen esa puerta.
