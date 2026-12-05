# K1.4-V3-R4 — resincronizar zonas interiores

## Plan y criterio de aceptación

Corregir los dos síntomas visuales aún reproducibles: la planta baja no desvanece el tejado hasta cambiar de nivel, y volver a entrar por la ventana no desvanece el tejado. Aceptación técnica: las zonas reevalúan el estado tras cambiar de planta, recuperan un solapamiento si falta `body_entered`, K1.4 pasa y una mutación de la resincronización falla en la aserción prevista.

## Resultado visual recibido

- El usuario informa que el tejado se desvanece al subir a planta 1; después también al bajar, pero sin subir primero permanece visible en planta baja.
- La visibilidad de las plantas se confirma como correcta.
- Al salir por la ventana el tejado reaparece, pero al volver a entrar no se desvanece.
- El cutaway/orden y la alternancia con la tecla 7 se confirman correctos.
- V3 no está aprobada. La respuesta numerada recibida fue 2, 3, 4 y 5; se conserva el “no” anterior para la entrada de planta baja.

## Cambio

`FloorManager.switch_player_to_floor()` ahora llama `refresh_for_player()` en las zonas del grupo `interior_zones` después de que cada planta haya aplicado visibilidad y modulación. Así el cambio de nivel reevalúa la habitación y vuelve a aplicar el fundido que el reset de la planta pudo borrar.

`InteriorZone` vuelve a buscar al jugador del grupo `player` cuando no sigue a ninguno; si el cuerpo ya solapa el `Area2D`, se hace cargo y actualiza el tejado aunque faltara la señal de entrada. Las señales existentes de entrada/salida y la espera hasta que el centro cruce al exterior permanecen activas.

## Verificación

- Godot 4.7.2 estable; proceso headless esperado y capturando stdout/stderr con `Start-Process -Wait`.
- `phaseK1_4_test_runner`: **34 aprobadas, 0 fallidas**, proceso 0. Evidencia: `evidence/phaseK14.stdout.txt` y `phaseK14.stderr.txt`.
- Mutación temporal: quitar la resincronización de `FloorManager`. Resultado **33 aprobadas, 1 fallida**, proceso 1; falla «Cambiar de planta resincroniza el tejado si se perdió la señal de entrada». Evidencia: `evidence/phaseK14_mutation.stdout.txt` y `phaseK14_mutation.stderr.txt`. La mutación se retiró y la suite limpia volvió a pasar.
- Verificador general equivalente, con los mismos 26 runners y smoke de menú de 300 fotogramas: **24/26 runners pasan**, smoke pasa. P14 falla 5 aserciones al no poder escribir `user://saves/test_slot.save`; K1.3e falla al crear su chunk temporal en `user://`. Evidencias: `evidence/verify_all.txt` y `verify_failures.txt`.
- El motor todavía registra `Failed to open log file for writing: user://logs/godot.log`; no impide esta suite.
- No se generó captura visual. La corrección aún requiere una nueva prueba de juego en la copia del usuario; tests headless no demuestran la apariencia visual.
- `tools/verify.ps1` indica por defecto `C:\Godot\Godot_v4.7.2-stable_win64_console.exe`, que no existe aquí. Se ejecutó su misma lista de runners y smoke con el Godot 4.7.2 instalado, esperando cada proceso GUI/console-subsystem mediante `Start-Process -Wait`.

## Revisión adversaria

- La resincronización ocurre después de `FloorLevel.set_active_floor()`, que restablece el alfa del tejado.
- La prueba de resincronización desactiva `monitoring` y borra el jugador seguido para no depender de una señal del `Area2D`.
- La prueba de solapamiento borra el jugador seguido mientras el cuerpo permanece dentro; la zona lo recupera en el paso de física.
- La mutación quita la llamada nueva del manager y demuestra que la aserción de recuperación detecta la regresión.
- Los archivos locales preexistentes de K1.3c y los cambios LFS no forman parte de R4.

## Siguiente paso

R4 ya está publicado en la rama `codex/k14-v3-r3` de la PR #5 contra `hhg-ptm:main`. Volver a validar V3 con esa copia actualizada. No iniciar K1.5 hasta recibir `OK V3`.

