# Última actualización: K1.5-D14 — Puertas/ventanas sin flotar en el cutaway

Fecha: 2026-12-10
HEAD de partida: `8a7136e` (D13)
Informe detallado: `reports/K1.5-D14-cutaway-puertas/REPORT.md`

---

## Validación de D13 (respuesta del usuario)

1. Casa cerrada por cuatro paredes bajas — **sí**
2. Jugador visible detrás de casa/bar — **sí**
3. La puerta ya no flota — **no**
4. Lateral oeste y bar sin afectar al vecino — **sí**
5. Fluidez e interior — **sí**

D13 no se cierra por la pregunta 3. D14 corrige lo que la medición demuestra.

## Qué se encontró (medido, no supuesto)

- **El hueco de la puerta en la oclusión exterior ya estaba bien**: 48 px de
  hueco sobre 48 px de zócalo, alineados en `behind_north` y `bar_behind`.
- **La ventana sí flotaba** en el corte exterior: su sprite mide 96 px y el
  zócalo ~52 px. El informe D13 decía que cabía; no cabía.
- **Dentro de la casa** el muro delantero se funde a 14 %, pero la puerta y las
  ventanas son sprites aparte y seguían **opacas**, así que parecían flotar
  sobre una pared casi invisible.

## Qué cambió

- `DoorInteractable` y `WindowInteractable` acompañan el fundido del cutaway
  interior con `set_cutaway_fade(alpha)` (misma curva que el shader).
- `WindowInteractable` oculta su sprite durante la oclusión exterior, como la
  puerta; la pieza de muro ya dibuja el hueco.
- `FloorLevel` calcula la base real de la pieza de muro (N/W a media celda,
  S/E en la celda vecina) y restaura la opacidad al salir o cambiar de planta.
- Tests V3-R13 nuevos (4 comprobaciones).

## Evidencia de esta ejecución

- `phaseK1_4_test_runner`: **141 passed, 0 failed** (antes 137).
- `phaseK1_5_test_runner`: **44 passed, 0 failed**.
- `tools/verify.ps1`: **VERIFY: ALL PASS** (27 runners + smoke).
- Mutación (quitar los dos arreglos): **139 passed, 2 failed**, con los dos
  FAIL nuevos. Los tests demuestran el fallo.
- Sonda regenerada: sin ventana flotante detrás; puerta/ventanas translúcidas
  dentro; bar y fachada sin regresiones.

## Validación visual (responder sí/no)

1. ¿Al pasar por detrás de la casa ves el hueco de la puerta dentro del zócalo,
   sin una puerta entera flotando encima?
2. ¿La ventana de esa pared ya no aparece flotando sobre el muro bajo?
3. ¿Al entrar en la casa, la puerta y las ventanas del muro delantero se funden
   con la pared en vez de quedar opacas?
4. ¿Al salir de la casa vuelven a verse opacas con normalidad?
5. ¿Se mantiene la fluidez y el resto del cutaway (casa cerrada, jugador
   visible) como en D13?

## Cómo validar

1. `godot --path src` y F5 (o abrir el proyecto).
2. Rodear la casa por detrás (norte) y por el lateral oeste; fijarse en la
   puerta y la ventana de la fachada sur.
3. Entrar en la casa y mirar el muro delantero: puerta y ventanas deben verse
   translúcidas, no opacas.
4. Salir y comprobar que recuperan su aspecto normal.
5. Repetir detrás del bar.

## Pendiente / no verificado

- Input físico real de teclado/ratón (las capturas usan teletransporte).
- Fluidez caminando en tiempo real (la sonda da ~60 FPS).
- Puertas/ventanas con `wall_side = AUTO` fuera del mundo de prueba.
- Diseño definitivo de personajes (aplazado por el usuario).
- Si la validación pide más matices, se abre D15; no se toca nada más hasta
  la respuesta.

---

Si las 5 respuestas son «sí», D14 cierra el cutaway y el siguiente bloque es el
**diseño definitivo de personajes** (aplazado) o **K2.1**, según elija el usuario.
