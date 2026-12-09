# Última actualización: K1.5-D12 — Cutaway estilo Project Zomboid (CASI CONSEGUIDO)

Fecha: 2026-12-09
HEAD: `0c6314b`
Informe detallado: `reports/K1.5-D12-cutaway/REPORT.md`

> **Estado: CASI CONSEGUIDO.** El usuario dio por buena la base y pidió dejarla
> así por ahora, sin más cambios, hasta elegir la siguiente tarea: «hay que
> matizarlo y mejorarlo». Puerta cerrada; las mejoras quedan para una futura
> K1.5-D13 (ver final del documento).

---

## Qué cambió en esta ejecución

- **La casa ya no desaparece.** Se sustituye la ocultación total por el patrón de
  Project Zomboid: al quedar el jugador detrás de un edificio se **quita el
  tejado** y se **cortan los muros** por encima de la línea de los pies. El
  suelo, las escaleras, los muebles y el zócalo de los muros se conservan; la
  casa sigue leyéndose como casa mientras el jugador aparece detrás.
- **Sin fundido y sin agujero.** El corte es duro (alfa 0 por encima de la
  línea), no un degradado alrededor del personaje.
- **Plantas superiores ocultas.** La losa de la planta alta vive en una banda
  `z` superior y taparía al jugador aunque se cortaran los muros de la planta
  baja. Se oculta solo la planta alta del edificio que ocluye, no la de la casa
  vecina.
- **Causa raíz de un primer intento fallido:** una pieza de muro se extruye
  ~208 px hacia arriba, así que sus píxeles altos caen en celdas al norte/oeste
  de la huella. El shader decidía por la celda del píxel y no cortaba justo lo
  que tapa al jugador (se le veían solo las piernas). Ahora comprueba también
  `v_piece_base` (la base de la pieza).
- **Suelo intacto.** Se elimina la sustitución del suelo interior por material
  de calle y la máscara del suelo. El shader del suelo ya no hace comparaciones
  de ocultación por píxel.
- **Sonda corregida.** La cámara tiene `position_smoothing_enabled`; tras un
  teletransporte se llama a `reset_smoothing()` para que el jugador quede
  encuadrado y las capturas sean fiables.

## Evidencia de esta ejecución

- `phaseK1_4_test_runner`: **134 passed, 0 failed** (V3-R12 comprueba: muro
  cortado a la altura de los pies, tejado fuera, planta alta ocultada, suelo
  conservado, delante/este/dentro sin corte, bar solo afecta a su edificio).
- `phaseK1_5_test_runner`: **44 passed, 0 failed**.
- `tools/verify.ps1`: **VERIFY: ALL PASS** (27 runners + smoke test del menú).
- Escaneo de los 27 runners: **0 `SCRIPT ERROR`**.
- Sonda `_occlusion_probe.tscn` sobre la escena principal (1280×720):

```
front        cell=(3, 0)    slice=false  roof_mask=false  upper_floor_visible=true
behind_north cell=(3, -6)   slice=true (cut=-52)  roof_mask=true/0.0  upper_floor_visible=false
behind_west  cell=(-1, -3)  slice=true (cut=-84)  roof_mask=true/0.0  upper_floor_visible=false
behind_ne    cell=(8, -6)   slice=false  (el jugador no queda tapado)
bar_behind   cell=(-11, -8) slice=true (cut=-564) roof_mask=false  upper_floor_visible=true
inside       cell=(3, -3)   slice=false  occ=true  cutaway interior normal
```

- FPS medidos en la sonda (2 s cada uno): `front = 49–63`, `behind_north =
  41–58`. No se reproduce caída de FPS al cortar; el uniform `slice_cut_y` se
  actualiza una vez por frame.
- Capturas revisadas en esta ejecución (en
  `C:\Users\cerbe\AppData\Roaming\Godot\app_userdata\CTA- New Origins\`):
  - `occlusion_behind_north.png`: el jugador se ve entero detrás de la casa; se
    ven el suelo de madera, la escalera y el zócalo de los muros; el tejado y la
    planta alta no están.
  - `occlusion_behind_west.png`: mismo resultado por el lateral oeste.
  - `occlusion_bar_behind.png`: el bar se abre igual (suelo y cajas visibles) y
    la casa vecina conserva su tejado rojo.
  - `occlusion_front.png`: fachada intacta con tejado, sin corte.
  - `occlusion_inside.png`: interior con el cutaway de siempre, sin verse afectado.
  - `occlusion_behind_ne.png`: desde el noreste no se corta (el jugador no está tapado).

## Criterios de aceptación que se dieron por buenos

1. ¿Al pasar por detrás de la casa (norte) sigues viendo que allí había una casa
   (suelo, escalera, muros), en vez de solo suelo?
2. ¿El personaje se ve entero detrás de la casa y del bar, sin quedar tapado?
3. ¿El corte de los muros y la desaparición del tejado se ven como un corte
   limpio (estilo Project Zomboid) y no como un desvanecido o un agujero?
4. ¿Funciona igual por el lateral oeste y detrás del bar, sin afectar a la casa
   vecina?
5. ¿Al caminar alrededor notas fluidez (sin el tirón anterior) y el interior de
   la casa sigue funcionando al entrar?

## Cómo validar (cuando se retome)

1. Ejecutar `godot --path src res://scenes/main/main.tscn` (o F5).
2. Rodear la casa por detrás (norte) y por el lateral oeste.
3. Repetir detrás del bar.
4. Caminar con teclado/ratón alrededor para valorar la fluidez real.
5. Entrar en la casa y comprobar el cutaway interior.

La puerta queda **cerrada como casi conseguida**: no hace falta responder ahora.

## Pendiente / no verificado

- **Diseño definitivo de personajes**: aplazado expresamente por el usuario.
- **Input físico real de teclado/ratón**: las sondas usan teleport y eventos
  sintéticos; el ratón/teclado reales quedan **no verificado**.
- **Sensación de lag en tiempo real**: no reproducida en la sonda (FPS estable);
  queda **no verificado** hasta que el usuario lo pruebe caminando.
- **Puertas/ventanas en el corte**: sus sprites no usan el shader de corte; si
  una puerta cae en la zona cortada puede quedar algo flotando sobre el zócalo.
  No se ha apreciado en las capturas revisadas, pero es el primer matiz a
  resolver en una futura D13.

---

## Siguiente tarea (a decidir por el usuario)

1. **K1.5-D13 — Matizar el cutaway** (recomendada, 1-2 sesiones): recortar u
   ocultar puertas/ventanas dentro de la huella, afinar la altura del corte y el
   borde del tejado, probar con el jugador pegado al muro.
2. **K2.1 — CrimeManager + Economy** + kit de arte Blender, si se aprueba el
   scope K2 (MVP o completo).
3. **Diseño definitivo de personajes**, hoy aplazado.

La limpieza legacy K1.3d sigue condicionada a aprobación explícita de V3.
