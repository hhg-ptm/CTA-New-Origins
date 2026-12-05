# Última actualización: K1.4-V3-R12 — la casa no se abre; silueta del jugador por encima

R12 corrige el intento de R11, que no era aceptable:

- **La casa ya no se abre desde fuera.** R11 ocultaba la planta alta, fundía el tejado y recortaba los muros al pasar por detrás, así que se veía el interior de la vivienda desde la calle. Ahora el edificio se queda opaco, con su planta alta, su tejado y sus muros.
- **El personaje ya no desaparece.** Cuando el edificio se interpone, se dibuja una silueta translúcida suya por encima de la casa, como una radiografía. Se ve dónde está sin abrir el edificio.
- **La detección cubre el camino real.** R11 comparaba profundidades y no detectaba el lado norte (`3,-6`). Ahora se detecta por las caras traseras (norte y oeste), con una celda de margen para el alero en la esquina noreste (`6,-6`, `3,-9`).
- **Delante de la fachada no hay silueta.** La casa se ve normal y el personaje también.
- **Dentro de la casa no cambia nada:** el recorte de muros, el fundido de tejado y la escalera siguen como en R9/R10.

Resultados de esta ejecución: `phaseK1_4` **129/0** (19 comprobaciones nuevas), `phaseK1_3b` **25/0**, `tools/verify.ps1` **VERIFY: ALL PASS** y `main.tscn` arranca sin errores. Informe: `reports/K1.4-V3-R12/REPORT.md`. Capturas inspeccionadas fuera de Git en `C:\Users\cerbe\AppData\Local\Temp\opencode\`: `r15_behind_3_-6.png` (casa sólida y silueta), `r15_behind_1_-6.png` (lateral oeste), `r16_edge_6_-6.png` y `r16_edge_3_-9.png` (esquina noreste), `r15_front.png` (calle delantera), `r15_inside.png` (interior) y `r15_bar.png` (bar).

## CÓMO PROBARLO

Abre el proyecto en Godot 4.7.2 desde esta misma carpeta (o haz `git pull origin main` si usas otra copia), pulsa **F5** y elige **Nueva partida**. No toques la tecla **7**.

1. **¿Sí/No?** Camina por detrás de la casa (lado norte) y por la esquina noreste: ¿ves la silueta del personaje en todo momento, sin que desaparezca?
2. **¿Sí/No?** Mientras caminas por detrás: ¿la casa sigue opaca, sin que se vea el interior de la vivienda desde fuera?
3. **¿Sí/No?** Vuelve a la calle delantera: ¿desaparece la silueta y se ve al personaje normal, con la casa completa?
4. **¿Sí/No?** Entra en la casa y sube a la planta 1: ¿el recorte interior, el tejado y la escalera siguen funcionando como antes?
5. **¿Sí/No?** Pasa por detrás del bar: ¿también aparece la silueta y la casa de al lado conserva su tejado? ¿Te vale este tratamiento de silueta translúcida?

Responde `OK V3` solo si las cinco son sí. Si falla alguna, indica el número y qué viste. No continúo con K1.5 antes de `OK V3`.

## Notas

- La silueta es una copia del personaje con alfa 0,72. Si la prefieres más tenue, más sólida, con contorno o de otro color, es un ajuste directo.
- Solo aparece en edificios que tengan su zona interior registrada. La casa y el bar la tienen; un edificio sin zona no la encendería.
- Se cubren las caras norte y oeste. Desde un lateral muy extremo, fuera de la columna de pantalla del edificio, no se dibuja.
- El resto de V3 no cambió: escalera, fundido simétrico de plantas, visión según la hora, memoria visual, puertas, ventanas, tejado y HUD siguen igual.
- Las capturas de esta ejecución están en la carpeta temporal indicada; no se suben al repositorio.
