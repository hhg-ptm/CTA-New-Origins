# Última actualización: K1.5-D11 — Oclusión de edificios (agujero alrededor del jugador)

Fecha: 2026-12-09
HEAD previo: `32c2764` (K1.5-D10c)
Informe detallado: `reports/K1.5-D11-oclusion/REPORT.md`

---

## Qué se corrigió en esta ejecución

- **Detrás de una casa el jugador ya no desaparece**: al quedar tapado por un
  edificio, muros, tejado y el suelo de la planta superior abren un **agujero
  suave en pantalla** alrededor de su pecho. La casa sigue opaca; solo se recorta
  el trozo que tapa al personaje, así que se ve a la vez al jugador y lo que hay
  a su alrededor.
- **No se agujerea la calle ni el interior**: el suelo solo participa en plantas
  superiores a la activa y, dentro de un edificio, manda el recorte de interiores
  (el agujero se cierra).
- **Funciona a cualquier zoom**: el centro se calcula en UV de pantalla y el
  radio se escala con la cámara; comprobado a 0.5×, 1× y 2×.
- **Transición suave**: al entrar o salir de la oclusión el agujero se abre y se
  cierra con un fundido corto (~1/6 s), sin cortes secos.
- Corregidos dos errores colaterales que ensuciaban la verificación:
  `CharacterViewport` en headless ya no llama a una API inexistente (phaseF) y la
  señal `edge_structure_changed` vuelve a conectar con su firma correcta
  (phaseK1_3e).

## Evidencia de esta ejecución

- `phaseK1_4_test_runner`: **132 passed, 0 failed** (V3-R12 reescrito: comprueba
  el agujero en muro, tejado y techo superior, y que delante/dentro no se abre).
- `phaseK1_5_test_runner`: **44 passed, 0 failed**.
- `tools/verify.ps1`: **VERIFY: ALL PASS**.
- Sonda `_occlusion_probe.tscn` sobre la escena principal:
  - `behind_north (3,-6)` y `behind_west (-1,-3)`: `hit=true`, agujero activo
    (`wall=true roof=true upper_ground=true strength=1.00`).
  - `bar_behind (-11,-8)`: agujero activo sobre el bar.
  - `front (3,0)`, `behind_ne (8,-6)` e `inside (3,-3)`: sin agujero.
- Capturas revisadas: `occlusion_behind_north.png`, `occlusion_behind_west.png`,
  `occlusion_bar_behind.png`, `occlusion_front.png`, `occlusion_inside.png` y las
  de zoom 2×/0.5×, en
  `C:\Users\cerbe\AppData\Roaming\Godot\app_userdata\CTA- New Origins\`.

## Validación visual (responder sí/no)

1. ¿Al pasar por detrás de la casa se ve al personaje dentro de un hueco suave,
   sin que el edificio se vuelva transparente ni se vea todo el interior?
2. ¿El hueco sigue al personaje de forma estable al caminar, sin parpadeos ni
   saltos, y se cierra al volver a la fachada?
3. ¿Funciona igual detrás del bar y por el lateral oeste de la casa?
4. ¿Al hacer zoom (rueda del ratón) el hueco mantiene un tamaño coherente con el
   personaje, sin taparlo ni abrir media pantalla?
5. ¿Dentro del edificio sigue funcionando el recorte de interiores de siempre y
   no aparece el hueco redondo?

## Cómo validar

1. Ejecutar `godot --path src res://scenes/main/main.tscn` (o F5).
2. Rodear la casa por la parte de atrás (norte) y por el lateral oeste.
3. Repetir detrás del bar.
4. Probar la rueda del ratón (zoom) estando detrás de la casa.
5. Entrar en la casa y comprobar el cutaway interior.
6. Responder las 5 preguntas anteriores.

## Pendiente / no verificado

- **Diseño definitivo de personajes**: aplazado expresamente por el usuario.
- **Input físico real de teclado/ratón**: las sondas usan teleport/eventos
  sintéticos; el ratón real queda **no verificado**.
- Sensación del agujero caminando en tiempo real (no solo teleport de sonda):
  pendiente de esta validación.

---

Cuando el usuario responda «sí» a las 5 preguntas, se cierra esta puerta y queda
pendiente el **diseño definitivo de personajes**, que el usuario aplazó.
