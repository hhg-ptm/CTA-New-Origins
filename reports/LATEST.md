# Última actualización: K1.4-V3-R8 — escalera real, planta progresiva y visión con memoria

R8 responde a lo que pediste después de R7:

- La escalera ya no es una baldosa plana: tiene 10 peldaños con huella, contrahuella y perfil, y una altura real de 192 px. La planta superior tiene un hueco de escalera para que se vean los peldaños.
- Al subir, la planta de arriba va apareciendo poco a poco: primero casi invisible, después translúcida y al final opaca. El personaje y la escalera se dibujan por encima para que no desaparezcan bajo el suelo.
- La visión funciona como en Project Zomboid: solo se ilumina lo que entra en el cono del personaje. Lo que dejas de mirar queda en memoria unos segundos y después se funde a negro. Es código original; no se ha copiado nada del juego.

Resultados de esta ejecución: `phaseK1_4` **96/0**, `phaseK1_3b` **25/0**, `tools/verify.ps1` **VERIFY: ALL PASS** y `main.tscn` arranca sin errores. Informe: `reports/K1.4-V3-R8/REPORT.md`. Capturas inspeccionadas fuera de Git en `C:\Users\cerbe\AppData\Local\Temp\opencode\`: `r10_main_stairs.png`, `r10_stairs_down_game2.png`, `r10_reveal_000/050/100.png` y `r10_vision_visible/memory/faded.png`.

## CÓMO PROBARLO

Abre el proyecto en Godot 4.7.2 desde esta misma carpeta (o haz `git pull origin main` si usas otra copia), pulsa **F5** y elige **Nueva partida**. No toques la tecla **7**.

1. **¿Sí/No?** Entra en la casa por la puerta sur, acércate a la base de la escalera y mírala: ¿se ven peldaños con altura y volumen, y ya no parece una baldosa o un cuadro en el suelo?
2. **¿Sí/No?** Camina hasta arriba: ¿la planta superior va apareciendo progresivamente (casi invisible, luego translúcida y al final opaca) sin que el personaje desaparezca ni se caiga por el hueco?
3. **¿Sí/No?** Desde la planta 1, recorre la escalera hacia abajo: ¿bajas caminando, sin teletransporte y sin caer por el hueco, y la planta baja sigue viéndose normal?
4. **¿Sí/No?** Mira a un lado y después gira la vista: ¿lo que ya habías visto queda unos segundos en penumbra y luego se apaga, mientras el resto del mundo sigue oscuro?
5. **¿Sí/No?** En la escena real (con HUD), ¿el personaje y la interfaz siguen legibles, y el sistema no rompe puertas, ventanas, tejado ni el cambio de planta?

Responde `OK V3` solo si las cinco son sí. Si falla alguna, indica el número y qué viste. No continúo con K1.5 antes de `OK V3`.

## Notas

- La oscuridad fuera del cono es intencionada: es el nuevo sistema de visión, no un fallo de iluminación. La iluminación de interiores sigue siendo K1.5.
- La memoria visual dura unos 2,5 s y tarda otros 1,8 s en fundirse. Si lo ves demasiado oscuro o demasiado lento, dímelo y lo ajusto.
- Las capturas de esta ejecución están en la carpeta temporal indicada; no se suben al repositorio.
