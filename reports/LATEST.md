# Última actualización: K1.5-D13 — Cutaway con plano horizontal real

Fecha: 2026-12-09
HEAD: `3bb21ae` (D12 cerrado como casi conseguido) + cambios de D13 sin commitear
Informe detallado: `reports/K1.5-D13-cutaway/REPORT.md`

---

## Qué cambió en esta ejecución

Se matizan los dos defectos vistos en las capturas de D12:

- **Las paredes lejanas ya no desaparecen.** El corte deja de ser una línea de
  pantalla y pasa a ser un **plano horizontal real**: cada muro conserva el 25 %
  inferior de su altura (`WALL_CUT_KEEP_FRACTION`), esté donde esté. La casa se
  ve cerrada por las cuatro caras, como una habitación en corte, en vez de una
  caja abierta por el fondo.
- **La puerta ya no flota.** `DoorInteractable` oculta su sprite mientras dura
  el corte; la pieza de muro ya dibuja el hueco. Al salir del corte reaparece.
- **El modo legacy (tecla 7) se conserva.** Las piezas de arista usan un
  material propio con corte por altura (UV); el `TileMapLayer` legacy mantiene
  el corte por línea de pantalla. Ambos comparten el mismo shader y sincronizan
  todos los parámetros.
- Las ventanas se quedan visibles: su sprite cabe en el zócalo y da detalle.

## Evidencia de esta ejecución

- `phaseK1_4_test_runner`: **137 passed, 0 failed** (V3-R12: plano horizontal,
  legacy intacto, puerta oculta/restaurada, shader compartido en modo altura).
- `phaseK1_5_test_runner`: **44 passed, 0 failed**.
- `tools/verify.ps1`: **VERIFY: ALL PASS** (27 runners + smoke test).
- Escaneo de los 27 runners: **0 `SCRIPT ERROR`**.
- Sonda `_occlusion_probe.tscn` (1280×720):
  - detrás norte/oeste: `slice=true`, `height_mode=true`, `keep=0.25`, tejado
    `0.0`, planta alta oculta;
  - delante, noreste y dentro: sin corte (el cutaway interior sigue normal);
  - bar: corte activo, casa vecina intacta;
  - FPS: `front 57–58`, `behind_north 58`.
- Capturas revisadas:
  - `occlusion_behind_north.png`: casa cerrada por cuatro paredes bajas, suelo,
    escalera, muebles y ventana; puerta oculta; jugador entero.
  - `occlusion_behind_west.png`: igual desde el oeste.
  - `occlusion_bar_behind.png`: bar cerrado con mobiliario; casa vecina con teja.
  - `occlusion_front.png` y `occlusion_inside.png`: sin regresiones.

## Validación visual (responder sí/no)

1. ¿Al pasar por detrás de la casa la ves cerrada por las cuatro paredes bajas,
   con su suelo, escalera y muebles, en vez de paredes que desaparecen?
2. ¿El personaje se ve entero detrás de la casa y del bar, sin que el zócalo le
   tape más que los pies como mucho?
3. ¿La puerta ya no flota sobre el muro cortado (se ve el hueco en el zócalo)?
4. ¿Funciona igual desde el lateral oeste y detrás del bar, sin afectar a la
   casa vecina?
5. ¿Notas la misma fluidez que antes y el interior de la casa sigue funcionando
   al entrar?

## Cómo validar

1. `godot --path src res://scenes/main/main.tscn` (o F5).
2. Rodear la casa por detrás (norte) y por el lateral oeste.
3. Repetir detrás del bar.
4. Caminar con teclado/ratón alrededor y entrar en la casa.

## Pendiente / no verificado

- **Input físico real de teclado/ratón**: las sondas usan teletransporte; el
  ratón/teclado reales quedan **no verificado**.
- **Sensación de lag en tiempo real**: no reproducida en la sonda (57–58 FPS);
  queda **no verificado** hasta que el usuario camine de verdad.
- **Diseño definitivo de personajes**: aplazado por el usuario.
- Si el usuario pide más matices (altura del zócalo, ventanas, bordes), se
  abriría una D14; no se toca nada más hasta su respuesta.

---

Si las 5 respuestas son «sí», D13 cierra el cutaway y el siguiente bloque es el
**diseño definitivo de personajes** (aplazado) o **K2.1**, según elija el usuario.
