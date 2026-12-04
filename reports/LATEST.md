# Última actualización: K1.4-V3-R9 — fundido en ambas plantas y visión día/noche

R9 responde a lo que pediste después de R8:

- **La planta de abajo también se funde.** Al subir, la planta superior entra poco a poco y la inferior (suelo, muros y muebles de la vivienda) sale a la vez. Al bajar ocurre lo mismo al revés. La calle, la plaza y las casas vecinas no desaparecen: el fundido se limita a la huella de la vivienda.
- **La visión ya no hace que todo parezca noche.** De día el mundo se ve completo y el velo apenas se nota; de noche oscurece en azul, pero la escena sigue legible y hay un círculo suave alrededor del personaje, en vez de un cono negro duro. Es el comportamiento que se ve en las capturas públicas de Project Zomboid; el código y el shader siguen siendo propios, no se ha copiado nada del juego.
- El mobiliario, las puertas y las ventanas de dentro de la casa también se funden con su planta. La farola, los objetos y los NPC de la calle conservan su aspecto normal.

Resultados de esta ejecución: `phaseK1_4` **105/0**, `phaseK1_3b` **25/0**, `tools/verify.ps1` **VERIFY: ALL PASS** y `main.tscn` arranca sin errores. Informe: `reports/K1.4-V3-R9/REPORT.md`. Capturas inspeccionadas fuera de Git en `C:\Users\cerbe\AppData\Local\Temp\opencode\`: `r11_main_ascent_050b.png`, `r11_ascend_050c.png`, `r11_descend_050b.png`, `r11_reveal_f0_00b/05b/10b.png`, `r11_reveal_f1_050b.png`, `r11_day_0800b.png` y `r11_night_2200b.png`.

## CÓMO PROBARLO

Abre el proyecto en Godot 4.7.2 desde esta misma carpeta (o haz `git pull origin main` si usas otra copia), pulsa **F5** y elige **Nueva partida**. No toques la tecla **7**.

1. **¿Sí/No?** Empiezas a las 08:00 y sales a la calle: ¿el mundo se ve claramente iluminado, sin esa sensación de noche permanente?
2. **¿Sí/No?** Entra en la casa y sube la escalera caminando: ¿la planta de arriba va apareciendo poco a poco **y** la de abajo se va fundiendo a la vez, mientras la calle y la farola siguen visibles?
3. **¿Sí/No?** Desde la planta 1 baja la escalera caminando: ¿la planta baja va apareciendo gradualmente y la superior se funde, sin teletransporte y sin caer por el hueco? ¿Al terminar, las dos vuelven a verse opacas?
4. **¿Sí/No?** Pulsa **T** dos veces (el HUD pasa a **x90**) y espera unos 10 segundos hasta que la hora se acerque a las 22:00; pulsa **T** otra vez para volver a x1: ¿la noche se ve oscura pero legible, con un círculo suave alrededor del personaje y sin un cono negro que borre el resto?
5. **¿Sí/No?** Mira a un lado y luego gira la vista: ¿lo ya visto queda unos segundos en penumbra y después se apaga, y siguen funcionando puertas, ventanas, tejado, HUD y cambio de planta?

Responde `OK V3` solo si las cinco son sí. Si falla alguna, indica el número y qué viste. No continúo con K1.5 antes de `OK V3`.

## Notas

- El fundido de la planta 0 está limitado a la vivienda para no borrar la calle. Si ves que desaparece algo fuera de la casa, dímelo: sería un fallo de la máscara.
- De noche todavía no hay farolas con charcos de luz cálida como en PZ; eso entra en la iluminación de K1.5. La noche actual usa oscuridad azulada ambiental más el círculo suave del personaje.
- La memoria visual dura unos 2,5 s y tarda otros 1,8 s en fundirse. Si de día el velo te parece excesivo o demasiado plano, se puede ajustar.
- Las capturas de esta ejecución están en la carpeta temporal indicada; no se suben al repositorio.
