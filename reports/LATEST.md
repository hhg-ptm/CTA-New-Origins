# Última actualización: K1.5-D11 — Oclusión total del edificio

Fecha: 2026-12-09
HEAD previo: `1df0282` (primera versión del agujero, rechazada por el usuario)
Informe detallado: `reports/K1.5-D11-oclusion/REPORT.md`

---

## Qué cambió en esta ejecución

- **La casa ya no se desvanece en parte: desaparece entera.** Al quedar el
  jugador detrás de un edificio desde la calle, se ocultan por completo muros,
  tejado, suelo interior y mobiliario/puertas/ventanas. No hay fundido parcial ni
  agujero alrededor del personaje: la huella del edificio deja de dibujarse de
  golpe y se ve al jugador y lo que hay detrás.
- **El suelo de la calle no se agujerea.** En la planta baja, las celdas de suelo
  interior se sustituyen temporalmente por el material de la calle contigua
  (asera/asfalto/hierba); al dejar de tapar, se restauran. En plantas superiores
  el suelo se oculta con la misma máscara que muros y tejado.
- **Causa raíz del fallo anterior localizada y corregida:** `map_to_local((0,0))`
  de Godot no devuelve `(0,0)` sino `(HALF_W, HALF_H)`. La máscara del shader
  restaba un origen sin ese desfase, así que ocultaba una huella desplazada una
  celda en X y dejaba restos (suelo marrón y alero rojo). Ahora el origen usa
  `layer.to_global(layer.map_to_local(Vector2i.ZERO))`.
- **Alero del tejado:** la máscara del tejado se amplía una celda para cubrir el
  vuelo de la textura y el `texture_origin`; ya no queda la banda roja del bar.
- **Trabajo por frame eliminado:** los uniforms de ocultación solo se recalculan
  cuando cambia la firma de oclusión (edificio, planta y celda), no en cada
  frame. El coste del shader es una comparación de celda por píxel solo cuando
  la máscara está activa.

## Evidencia de esta ejecución

- `phaseK1_4_test_runner`: **133 passed, 0 failed** (V3-R12 comprueba que muro,
  tejado y suelo superior se ocultan por huella; delante/este/dentro no).
- `phaseK1_5_test_runner`: **44 passed, 0 failed**.
- `tools/verify.ps1`: **VERIFY: ALL PASS**.
- 28 runners de test ejecutados en esta sesión: **0 `SCRIPT ERROR`**.
- Sonda `_occlusion_probe.tscn` sobre la escena principal (1280×720):

```
front        cell=(3, 0)    mask=false  (pared/tejado/suelo superior visibles)
behind_north cell=(3, -6)   mask=true   wall=true/0.0 roof=true/0.0 upper_ground=true/0.0
behind_west  cell=(-1, -3)  mask=true   wall=true/0.0 roof=true/0.0 upper_ground=true/0.0
behind_ne    cell=(8, -6)   mask=false
bar_behind   cell=(-11, -8) mask=true   wall=true/0.0 roof=true/0.0 upper_ground=true/0.0
inside       cell=(3, -3)   occ=true    mask=false (cutaway interior normal)
```

- FPS medidos en la sonda (2 s cada uno): `front = 39–47`, `behind_north =
  42–51`. **No se reproduce caída de FPS al ocultar**; de hecho detrás suele ir
  igual o algo más rápido al desaparecer geometría. El tirón percibido por el
  usuario no queda confirmado en este entorno (ver «no verificado»).

- Capturas revisadas en esta ejecución (en
  `C:\Users\cerbe\AppData\Roaming\Godot\app_userdata\CTA- New Origins\`):
  - `occlusion_behind_north.png`: sin casa, sin restos de muro/tejado/suelo; el
    jugador se ve sobre la calle y la plaza ocupa el hueco.
  - `occlusion_behind_west.png`: mismo resultado por el lateral oeste.
  - `occlusion_bar_behind.png`: el bar desaparece entero y se ve el suelo de la
    calle; la banda oscura del fondo es el asfalto de la calle, no un hueco.
  - `occlusion_front.png`: fachada intacta, sin ocultación.
  - `occlusion_inside.png`: interior con cutaway normal, sin ocultación.
  - `occlusion_behind_ne.png`: desde el este no se oculta (el jugador no está
    tapado).

## Validación visual (responder sí/no)

1. ¿Al pasar por detrás de la casa (norte) la casa desaparece **entera**, sin
   dejar restos de muro, tejado, suelo ni muebles?
2. ¿El hueco que deja la casa se ve como la calle/plaza de alrededor, sin un
   parche negro ni un borde raro?
3. ¿Funciona igual detrás del bar y por el lateral oeste de la casa?
4. ¿Al caminar de verdad por detrás (teclado/ratón, no solo la sonda) notas el
   tirón que comentabas, o ahora va fluido?
5. ¿Dentro de la casa sigue funcionando el recorte de interiores de siempre, sin
   que la casa desaparezca desde dentro?

## Cómo validar

1. Ejecutar `godot --path src res://scenes/main/main.tscn` (o F5).
2. Rodear la casa por la parte de atrás (norte) y por el lateral oeste.
3. Repetir detrás del bar.
4. Caminar con teclado/ratón alrededor para valorar la fluidez real.
5. Entrar en la casa y comprobar el cutaway interior.
6. Responder las 5 preguntas anteriores.

## Pendiente / no verificado

- **Diseño definitivo de personajes**: aplazado expresamente por el usuario.
- **Input físico real de teclado/ratón**: las sondas usan teleport y eventos
  sintéticos; el ratón/teclado reales quedan **no verificado**.
- **Sensación de lag en tiempo real**: no reproducida en la sonda (FPS estable);
  queda **no verificado** hasta que el usuario lo pruebe caminando.
- **Relleno del suelo en la planta baja**: usa el material de la calle contigua;
  en la esquina de la casa que solapa con la zona de hierba puede mostrar acera
  en vez de hierba. Es un detalle visual menor, pendiente de pulir si se nota.

---

Cuando el usuario responda «sí» a las 5 preguntas, se cierra esta puerta y queda
pendiente el **diseño definitivo de personajes**, que el usuario aplazó.
