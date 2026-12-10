# Última actualización: K1.5-D16 — Solo desaparece la parte de arriba

Fecha: 2026-12-10
HEAD de partida: `625a0eb` (K1.5-D15)
Informe detallado: `reports/K1.5-D16-solo-parte-arriba/REPORT.md`
Estado: **implementado y probado; pendiente de tu validación visual (detenido aquí)**

---

## Qué pediste

«Se sigue viendo el interior de la casa, a parte, quiero que si solo la planta de
arriba tapa al personaje, solo desaparezca la parte de arriba de la casa.
Checkealo».

## Qué encontré al comprobarlo

Antes de tocar nada medí **qué planta tapa de verdad** al jugador con los muros
reales y el orden del Y-sort:

- **A 1 celda detrás** de la casa, la trasera de la planta baja se dibuja por
  delante del jugador y lo oculta entero (lo comprobé con una captura forzando
  «solo parte de arriba»: el personaje desaparecía por completo). Ahí el corte
  completo es correcto.
- **A 5 celdas detrás**, los pies del jugador ya están por encima de la
  coronación de los muros de la planta baja: solo la planta alta se cruza con
  su sprite. Ahí el corte completo sobraba.

## Qué cambió

- `FloorLevel.wall_covers_player()` dice si los muros de esa planta se dibujan
  por delante del jugador y se cruzan con su sprite (110 px de alto). Los muros
  traseros, que se dibujan antes que él, no cuentan.
- `FloorManager._lowest_covering_floor()` empieza el corte en la **primera
  planta que de verdad lo tapa**. Si la planta baja no llega, solo desaparecen
  la planta alta y su tejado: la planta baja conserva sus **cuatro paredes
  completas, puerta y ventana**.
- Pegado a la casa y desde la fachada se mantiene el corte completo de D13/D15
  (la planta baja sí tapa o se abre por proximidad).
- El interior que queda a la vista desde arriba sigue contando como conocido
  para la percepción (D15).

## Evidencia de esta ejecución

- `phaseK1_4_test_runner`: **161 passed, 0 failed** (+9 comprobaciones nuevas).
- `phaseK1_5_test_runner`: **44/0** · `phaseK2_1_test_runner`: **53/0**.
- `tools/verify.ps1`: **VERIFY: ALL PASS** (28 runners + smoke).
- Mutación (forzar corte desde la planta baja siempre): **157/4**, con los FAIL
  esperados.
- Sonda 1280×720:
  - delante / este / detrás / noreste: `from=0`, `slice=true`, planta alta
    oculta → corte completo (sin cambios);
  - `deep_north` (5 celdas detrás): `from=1`, **planta baja sin cortar**,
    tejado de la planta alta oculto, `vis(casa)=1.00`;
  - lejos: `from=-1`, corte apagado; bar: `from=0` sin tocar la casa vecina;
  - FPS: `front 61.0`, `behind_north 60.0`.
- Capturas revisadas: `occlusion_deep_north.png` (planta baja intacta con puerta
  y ventana, sin planta alta ni tejado, jugador visible), `occlusion_front.png`,
  `occlusion_behind_north.png`.

## Cómo verlo (2 minutos)

1. F5 (Nueva partida).
2. Acércate a la casa por la fachada: corte completo y interior visible.
3. Camina **hacia atrás** (norte) hasta que tu personaje quede por encima de los
   muros de la planta baja.
4. Comprueba que ahí **solo desaparece la parte de arriba** y la planta baja
   mantiene las cuatro paredes, la puerta y la ventana.
5. Vuelve a acercarte y comprueba que se recupera el corte completo.

## Preguntas de validación (responder sí/no)

1. ¿Se sigue viendo el interior de la casa desde fuera, como en D15?
2. Cuando estás bastante detrás y solo la planta alta se cruza con tu personaje,
   ¿desaparece solo la parte de arriba y la planta baja conserva sus cuatro
   paredes completas, con puerta y ventana?
3. ¿Pegado a la casa (a una celda) sigue funcionando el corte completo, de modo
   que el personaje se ve y no queda tapado por la casa?
4. ¿El cambio entre «corte completo» y «solo parte de arriba» al alejarte y
   volver se siente natural, sin saltos raros?
5. ¿El bar y las casas vecinas siguen igual (sin cortes cruzados entre
   edificios)?

## Límites conocidos

- **Input físico real** y sensación del cambio caminando: **no verificado** (la
  sonda teletransporta).
- Edificios de 3+ plantas: la regla es general, pero solo hay casa de 2 plantas
  y bar de 1 en el mundo de prueba.
- Casas del chunk OSM: aún sin interiores (K4).
- K2.1a/K2.1b siguen en main sin cambios (`phaseK2_1_test_runner` 53/0).
