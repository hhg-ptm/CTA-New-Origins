# Última actualización: K1.4-V3-R10 — escalera interior y cámara sin tirón

R10 responde a lo que pediste después de R9:

- **La escalera ya no se ve por fuera de la casa.** Cada planta dibujaba su copia del tramo; la de planta alta se pintaba sobre la fachada cuando estabas en la calle. Ahora solo se dibuja la copia de la planta activa: desde la calle no hay escalera colgada y dentro de la casa el tramo sigue viéndose.
- **Subir y bajar ya no pega un tirón al final.** La cámara colgaba del jugador y se reparentaba al cambiar de planta, lo que reiniciaba su suavizado y resolvía de golpe el retraso acumulado en la rampa. Ahora la cámara vive en un padre estable y sigue al jugador a mano: en la medición de esta ejecución el cambio de planta mueve la cámara 4,75 px al subir y 4,74 px al bajar, menos que un paso normal (6,65 px).

Resultados de esta ejecución: `phaseK1_4` **110/0**, `phaseK1_3b` **25/0**, `tools/verify.ps1` **VERIFY: ALL PASS** y `main.tscn` arranca sin errores. Informe: `reports/K1.4-V3-R10/REPORT.md`. Capturas inspeccionadas fuera de Git en `C:\Users\cerbe\AppData\Local\Temp\opencode\`: `r12_final_outside_a/b/c.png` (tres fachadas sin escalera), `r12_final_floor1.png` y `r12_final_ascent.png`.

## CÓMO PROBARLO

Abre el proyecto en Godot 4.7.2 desde esta misma carpeta (o haz `git pull origin main` si usas otra copia), pulsa **F5** y elige **Nueva partida**. No toques la tecla **7**.

1. **¿Sí/No?** Desde la calle, rodea la casa mirando las tres fachadas: ¿la escalera ya no aparece colgada de la pared exterior?
2. **¿Sí/No?** Entra en la casa y sube la escalera caminando (sin pulsar [E]): ¿al llegar arriba el encuadre ya no pega un tirón ni un salto brusco?
3. **¿Sí/No?** Baja la escalera caminando: ¿al llegar abajo tampoco hay tirón, y el cambio de planta se siente continuo?
4. **¿Sí/No?** Dentro de la casa, en planta 0 y en planta 1, ¿la escalera se sigue viendo y se puede recorrer con normalidad?
5. **¿Sí/No?** ¿El fundido de ambas plantas y la visión de día/noche de R9 siguen funcionando como antes?

Responde `OK V3` solo si las cinco son sí. Si falla alguna, indica el número y qué viste. No continúo con K1.5 antes de `OK V3`.

## Notas

- La cámara se cuelga del `YSortRoot` de la planta inicial para no salir del árbol al reparentar al jugador. Es una solución estable en este mundo de dos plantas; si en el futuro ese nodo pudiera ocultarse, se movería a un ancla propia del mundo.
- Los 4,75 px del cambio de planta vienen del 3 % final del tramo que se resuelve al pisar el rellano; es menos que un paso normal y no debería notarse, pero la validación final es tuya.
- El resto de V3 no cambió: fundido simétrico de plantas, visión según la hora, memoria visual, puertas, ventanas, tejado y HUD siguen igual.
- Las capturas de esta ejecución están en la carpeta temporal indicada; no se suben al repositorio.
