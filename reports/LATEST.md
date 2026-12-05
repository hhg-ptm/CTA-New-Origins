# Última actualización: K1.4-V3-R11 — el edificio ya no tapa al personaje por detrás

R11 responde a lo que señalaste después de dar V3 por buena:

- **La casa ya no oculta al personaje al pasar por detrás.** No era un efecto de K1.5 (iluminación): entra dentro de V3, en la transparencia de muros y la ocultación de tejados. Al estar detrás de la casa, el edificio se interpone entre la cámara y tú. Ocultar solo las paredes y el tejado no bastaba: la losa del piso superior se dibuja por encima del jugador. Ahora se recorta el edificio que tapa (planta alta, tejado y muros cercanos), igual que cuando entras en la planta baja.
- **Solo se recorta cuando hace falta.** Delante de la fachada, en la calle, la casa se sigue viendo completa, con su tejado y su planta alta. Detrás del bar también se ve al personaje y la casa vecina conserva su tejado.

Resultados de esta ejecución: `phaseK1_4` **121/0** (11 comprobaciones nuevas), `phaseK1_3b` **25/0**, `tools/verify.ps1` **VERIFY: ALL PASS** y `main.tscn` arranca sin errores. Informe: `reports/K1.4-V3-R11/REPORT.md`. Capturas inspeccionadas fuera de Git en `C:\Users\cerbe\AppData\Local\Temp\opencode\`: `r13_fix_behind.png` (personaje visible detrás de la casa), `r13_fix_front.png` (casa completa delante), `r13_fix_inside.png` (interior sin cambios) y `r13_fix_bar_behind2.png` (bar recortado, casa vecina intacta).

## CÓMO PROBARLO

Abre el proyecto en Godot 4.7.2 desde esta misma carpeta (o haz `git pull origin main` si usas otra copia), pulsa **F5** y elige **Nueva partida**. No toques la tecla **7**.

1. **¿Sí/No?** Camina por detrás de la casa (el lado opuesto a la puerta): ¿ves al personaje en todo momento, sin que la casa lo tape?
2. **¿Sí/No?** Vuelve a la calle delantera: ¿la casa recupera su tejado y su planta alta, sin quedar recortada?
3. **¿Sí/No?** Entra en la casa y recorre planta 0 y planta 1: ¿el recorte de muros y tejado dentro sigue funcionando como antes?
4. **¿Sí/No?** Pasa por detrás del bar: ¿también se ve al personaje y la casa de al lado conserva su tejado?
5. **¿Sí/No?** ¿La escalera, el fundido de plantas y la visión de día/noche de R9/R10 siguen funcionando igual?

Responde `OK V3` solo si las cinco son sí. Si falla alguna, indica el número y qué viste. No continúo con K1.5 antes de `OK V3`.

## Notas

- El recorte al pasar por detrás es binario: la planta alta y el tejado se ocultan de golpe al cruzar la esquina, no con un fundido. Es el mismo lenguaje visual que ya usa el juego al entrar en la planta baja. Si prefieres un fundido suave, se puede ajustar.
- Solo se aplica por la parte trasera del edificio. Desde un lateral muy extremo, fuera de su columna de pantalla, la casa no se recorta.
- El resto de V3 no cambió: escalera, fundido simétrico de plantas, visión según la hora, memoria visual, puertas, ventanas, tejado y HUD siguen igual.
- Las capturas de esta ejecución están en la carpeta temporal indicada; no se suben al repositorio.
