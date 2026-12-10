# Última actualización: K1.5-D17 — El interior ya no se ve desde fuera

Fecha: 2026-12-10
HEAD de partida: `30eff41` (K1.5-D16)
Informe detallado: `reports/K1.5-D17-interior-oculto/REPORT.md`
Estado: **implementado y probado; pendiente de tu validación visual (detenido aquí)**

---

## Qué pasó

D15 (abrir la casa por proximidad para «leer» el interior) salió de una mala
lectura de tu mensaje anterior. Era justo lo contrario de lo que quieres: la
fachada se cortaba sin que el edificio tapara al personaje y quedaba la sala a
la vista. Retirada.

## Qué cambia ahora

- **Desde fuera, la casa y el bar se ven cerrados**: sin corte, con tejado, con
  planta alta, puerta y ventanas. Ya no se abre por estar cerca.
- **El interior no se marca como conocido** desde la calle (`PerceptionSystem`
  solo revela la huella del edificio en el que estás dentro).
- **Si solo la planta alta tapa al personaje**, desaparecen sus muros y el
  tejado baja hasta el techo de la planta baja: la casa queda como una vivienda
  de una planta con su tejado de tejas, cerrada, y tú te ves entero detrás.
  (El primer intento dejaba la losa de madera y se veía el hueco de la escalera;
  se descartó.)
- Al alejarte o volver, el tejado recupera su altura.

## Evidencia de esta ejecución

- `phaseK1_4_test_runner`: **162 passed, 0 failed**.
- `phaseK1_5_test_runner`: **44/0** · `phaseK2_1_test_runner`: **53/0**.
- Mutaciones: desactivar el tejado-techo → **1 fail** esperado; volver a
  revelar la huella del oclusor → **1 fail** esperado.
- Sonda: delante / este / bar desde la calle → `slice=false`, tejado puesto,
  `vis=0.00` (interior no revelado). A 5 celdas detrás → `from=1`, planta baja
  intacta, tejado bajado, `vis=0.00`.
- Capturas revisadas: `occlusion_front.png` y `occlusion_bar_street.png` (casas
  cerradas), `occlusion_deep_north.png` / `occlusion_deep_far.png` (solo
  desaparece la parte de arriba, con tejado, personaje visible).
- FPS: 59.9 delante, 58.8 detrás.

## Límite que sigue abierto

Pegado a la casa (a una celda detrás) el muro de la planta baja es lo que tapa
al personaje. Ahí no se puede a la vez ocultar el interior y verte: el techo
que cerraría la casa también tapa tu cuerpo. Hoy se abre la planta baja (muros
al 25 %) para que te veas, y por eso ahí se ve la sala. **Es la pregunta 5.**

## Cómo verlo (2 minutos)

1. F5 (Nueva partida).
2. Ponte delante de la casa y en la acera del bar: deben verse cerradas y sin
   interior.
3. Aléjate por detrás (hacia el norte) hasta que tu personaje quede por encima
   de los muros de la planta baja: solo debe desaparecer la parte de arriba.
4. Vuelve a acercarte y comprueba que la casa recupera su altura.

## Preguntas de validación (responder sí/no)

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

## Pendiente / no verificado

- Input físico real y transición caminando (la sonda teletransporta).
- Edificios de 3+ plantas; casas del chunk OSM (K4, sin interiores).
