# Última actualización: K1.5-D15 — El interior se ve desde fuera

Fecha: 2026-12-10
HEAD de partida: `1ea7611` (K2.1b)
Informe detallado: `reports/K1.5-D15-interior-visible/REPORT.md`
Estado: **implementado y probado; pendiente de tu validación visual (detenido aquí)**

> Nota: el identificador D14 ya lo ocupa el fundido de puertas/ventanas con el
> cutaway (`reports/K1.5-D14-cutaway-puertas/`). Este matiz se numera D15.

---

## Defecto corregido

Confirmaste que D13 se acercaba a lo pedido, pero el interior de la casa **no se
percibía desde fuera**: «solo cuando el personaje ve las cosas aparecen en
pantalla; si no he entrado a una casa, no sé lo que hay dentro».

Causa: D13 abría el cutaway solo cuando el edificio **tapaba** al jugador, y
`is_occluding_player()` lo limitaba a las caras norte/oeste. Delante de la
fachada o desde el este había que entrar. Además, las celdas interiores quedaban
fuera del cono de visión (los muros bloquean la línea de visión) y la máscara de
percepción las apagaba.

## Qué cambió en esta ejecución

- **Apertura por proximidad desde cualquier cara.** `InteriorZone.is_revealable()`
  abre el edificio si el jugador está a menos de **2,5 celdas** de su huella,
  aunque no lo tape. Se conserva el corte de D13 y el fundido de sprites de D14
  (tejado fuera, planta alta oculta, muros al 25 % inferior, puertas y ventanas
  ocultas durante el corte).
- **El interior cuenta como conocido.** `PerceptionSystem` recibe
  `get_reveal_footprint()` y marca esas celdas como visibles, así el mobiliario
  no depende del cono de visión ni de la memoria.
- Solo se revela el edificio activo; las casas vecinas conservan su tejado y su
  planta alta.

## Evidencia de esta ejecución

- `phaseK1_4_test_runner`: **152 passed, 0 failed** (+15 comprobaciones nuevas:
  10 de D15 y 5 de D14 para puerta/ventana).
- `phaseK1_5_test_runner`: **44 passed, 0 failed**.
- `tools/verify.ps1`: **VERIFY: ALL PASS** (28 runners + smoke test).
- Escaneo de los 28 runners: **0 `SCRIPT ERROR`**.
- Sonda `_occlusion_probe.tscn` (1280×720):
  - delante, este y detrás: `near=true`, `slice=true`, tejado `0.0`, planta alta
    oculta, `vis(casa)=1.00`;
  - lejos: `near=false`, `slice=false`, tejado y planta alta vuelven,
    `vis(casa)=0.42` (memoria);
  - bar desde la calle: `near=true`, corte activo, `vis(bar)=1.00`, casa vecina
    intacta;
  - FPS: `front 60.9`, `behind_north 60.0`.
- Capturas revisadas: `occlusion_front.png`, `occlusion_street_east.png`,
  `occlusion_behind_north.png`, `occlusion_bar_street.png`, `occlusion_far.png`.

## Cómo verlo (2 minutos)

1. F5 (Nueva partida).
2. Acércate a la casa **por la fachada (sur)** y **no entres**: mira si se lee el
   interior (suelo, escalera, muebles, ventana).
3. Rodéala por el **este**, por **detrás (norte)** y por el **oeste**.
4. Aléjate unos pasos: debe volver a verse entera (tejado + planta alta) y el
   corte apagarse.
5. Acércate al **bar desde la calle (este)**.

## Preguntas de validación (responder sí/no)

1. ¿Ves el interior de la casa (suelo, escalera, muebles, ventana) desde la
   calle, delante de la fachada, sin haber entrado?
2. ¿También se ve desde el lateral este, detrás y por el oeste, y la casa sigue
   leyéndose cerrada por sus cuatro paredes bajas?
3. ¿Al alejarte de la casa vuelve a verse entera, con tejado y planta alta, sin
   que el corte quede encendido?
4. ¿Desde la calle se ve el interior del bar sin afectar al tejado ni a la planta
   alta de la casa vecina?
5. ¿El mobiliario se mantiene visible aunque el personaje no lo esté mirando
   directamente (no aparece y desaparece con el cono de visión)?

## Siguiente

- Si las 5 son «sí»: el cutaway queda cerrado y continúa **K2.1c — Precios
  dinámicos** (el precio sube al agotarse el stock y baja al reponerse, visible
  en la tienda) y luego K2.1d integración.
- Si alguna es «no»: se abre D16 con el matiz concreto, sin tocar nada más.

## Límites conocidos

- **Input físico real de teclado/ratón**: las sondas usan teletransporte; queda
  **no verificado**.
- **Sensación de lag caminando**: no reproducida (60 FPS en sonda); **no
  verificado** hasta que camines de verdad.
- **Casas del chunk OSM**: `ChunkStreamer` aún no genera interiores (K4), así que
  la revelación solo aplica a casa y bar de prueba.
- **Estética del corte frontal en movimiento**: falta tu vuelta caminando.

## Estado de K2.1 (ya en main, sin regresión)

- K2.1a dinero + HUD y K2.1b testigos: `phaseK2_1_test_runner` **53/0**,
  informes en `reports/K2.1-crimen-economia/`. Este cambio no toca esa capa.
- Solo el robo usa testigos; las zonas restringidas siguen como alarma directa.
