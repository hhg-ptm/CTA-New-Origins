# Última actualización: K1.4-V3-R6 — rampa física, cutaway solo interior y suelo de planta 1

R6 corrige lo que quedaba de V3: el suelo de la planta 1 se separa en su propia banda `z` para que los muros de la planta baja no lo tapen; las escaleras pasan de `[E]` a una rampa de tres celdas que se recorre caminando y cambia de planta al llegar al extremo sin salto de posición; y el cutaway se apaga fuera del edificio y solo se activa dentro de la planta ocupada.

La animación de caída instantánea queda anotada para una fase posterior, como pediste; el resultado de la caída ya está aceptado.

Resultados de esta ejecución: `phaseK1_4` **67/0** (incluye recorrido real con entrada de movimiento en ambos sentidos), `phaseK1_3b` **25/0**, `phaseK1_3a-ter` **53/0** y `tools/verify.ps1` **26 runners + smoke, VERIFY: ALL PASS**. Informe: `reports/K1.4-V3-R6/REPORT.md`. Capturas inspeccionadas fuera de Git: `C:\Users\cerbe\AppData\Local\Temp\opencode\r6_outside.png`, `r6_inside_ground.png`, `r6_upstairs.png`, `r6_stairs_mid.png` y `r6_bar.png`.

## QUÉ DEBES COMPROBAR TÚ

En GitHub Desktop, rama `main`, pulsa **Pull origin**. Abre el proyecto en Godot 4.7.2, pulsa **F5** y elige **Nueva partida**. No toques la tecla **7**: el modo legacy es solo comparación.

1. **¿Sí/No?** Al subir a la planta 1, ¿el suelo de la habitación se ve completo y ya no parece un agujero negro?
2. **¿Sí/No?** Sin pulsar `E`, ¿caminar por la rampa de la casa te sube a la planta 1 justo al llegar al extremo, sin aparecer en otro sitio?
3. **¿Sí/No?** Sin pulsar `E`, ¿recorrer la rampa en sentido contrario te baja a la planta 0 sin caerte por el camino?
4. **¿Sí/No?** En la calle, ¿las paredes se ven completas (sin difuminado) y, al entrar, se funden las paredes delanteras sin taparte al personaje?
5. **¿Sí/No?** Pulsar `E` sobre la rampa ya no te teletransporta; el cambio de planta solo ocurre al caminar hasta el extremo.

Responde `OK V3` solo si las cinco son sí. Si falla alguna, indica el número y qué viste. No continúo con K1.5 antes de `OK V3`.

## Notas

- La rampa está en la casa: entra por la puerta sur, ve a la columna de escalones y camina hasta el extremo superior.
- El interior se ve oscuro fuera del círculo de la linterna porque la iluminación de interiores es K1.5; no es un fallo de esta puerta.
- Las capturas de esta ejecución están en la carpeta temporal indicada; no se suben al repositorio.
