# K1.4-V3-R3 — sincronizar el fundido del tejado

## Plan y aceptación

Reproducir la entrada a planta baja y la salida/reentrada por ventana con señales físicas de `Area2D`; detectar si el alfa visual se desincroniza del destino cacheado; corregirlo y demostrar que una mutación vuelve a fallar. Aceptación: suite K1.4 sin fallos, recuperación ante un reset externo del alfa y ninguna regresión en el smoke del menú.

## Observación visual recibida

- Planta baja: el tejado solo se desvanece después de subir a la primera planta; si no sube, permanece visible. Se interpreta como V3-1 **no**.
- Planta baja oculta el interior superior y al subir se muestra: V3-2 **sí**.
- El tejado reaparece al salir por la ventana, pero no se desvanece al volver a entrar: V3-3 **no**.
- Cutaway y alternancia con 7 funcionan: V3-4 **sí**.

## Cambio

`InteriorZone._fade_roof()` ya no asume que el alfa real coincide con `_target_alpha`. Si otro sistema restablece el tejado a opaco mientras la zona sigue apuntando a transparente, la zona inicia un nuevo tween una vez terminado el anterior. Un tween que ya está moviendo el alfa no se reinicia en cada frame.

`phaseK1_4_test.gd` añade interacciones de física real: entrada, salida y reentrada en planta baja sin visitar la planta superior; ida y vuelta de planta con el jugador dentro; reset externo del alfa; y dos reentradas por el límite de la zona superior. Las llamadas directas previas se conservan para cubrir transiciones específicas.

## Verificación de esta ejecución

- Godot 4.7.2 estable. Las imágenes locales de otra copia del proyecto se compararon con los OID SHA-256 de los punteros LFS y coincidieron. Se reutilizó la caché `.godot/imported` local ignorada; los PNG del checkout se restauraron a punteros LFS y no se incluyeron.
- `phaseK1_4_test_runner`: **32 aprobadas, 0 fallidas**, proceso 0. Evidencia: `evidence/phaseK14.stdout.txt`.
- Mutación temporal: devolver inmediatamente cuando `_target_alpha` coincide, ignorando el alfa efectivo. Resultado: **31 aprobadas, 1 fallida**, proceso 1; falla «La zona recupera el tejado si otro sistema restablece su alfa». Evidencia: `evidence/phaseK14_mutation.stdout.txt` y `phaseK14_mutation.stderr.txt`. La mutación fue retirada y se repitió la suite limpia con 32/0.
- Ejecución general equivalente al verificador: **24/26 runners pasan** y smoke del menú principal, 300 fotogramas, pasa. P14 falla 4/9 aserciones al no poder escribir `user://saves/test_slot.save`; K1.3e falla al crear su chunk temporal en `user://`. Evidencias: `evidence/verify_all.txt` y `verify_failures.txt`.
- Godot registra `Failed to open log file for writing: user://logs/godot.log`; el error no impide completar K1.4 ni el smoke.
- No se capturó una imagen nueva ni se midió FPS/arranque interactivo. La observación visual del usuario aún no está resuelta de forma comprobable en su copia: el test físico headless de entrada y reentrada sí pasa. La hipótesis de que se estuviera ejecutando una copia anterior a R2 no está verificada.

## Revisión adversaria

- Los tests de entrada/salida usan el `Area2D` activo y el motor de física, no solo llamadas manuales a callbacks.
- La mutación detecta específicamente el guard que ocasiona el alfa obsoleto.
- La cache de texturas no se modificó; no se introdujeron assets ni dependencias.
- Los PNG y cambios previos ajenos del worktree no deben entrar en el commit.
- La escena sigue necesitando revisión visual V3 después de actualizar la rama de PR #4. No iniciar K1.5 hasta recibir `OK V3`.

## Siguiente paso

La PR #4 (R2) se fusionó durante esta revisión. Publicar R3 en una rama nueva, `delgadomin:codex/k14-v3-r3`, y abrir una PR nueva contra `hhg-ptm/CTA-New-Origins:main`. Luego pedir la validación visual usando esa rama. Si los mismos fallos persisten, registrar captura y posición/celda del HUD para localizar qué evento real no se activa.
