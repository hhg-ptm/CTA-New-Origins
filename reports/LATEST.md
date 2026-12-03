# Última actualización: K1.4-V3-R7 — rampa gradual y caída animada

R7 corrige los dos fallos que encontraste al probar R6:

- La rampa ya no cambia de planta al entrar en el tercer escalón. Ahora la altura sube/baja de forma continua mientras caminas y el cambio se dispara al completar el 97 % del tramo. Unos raíles físicos impiden entrar por los lados o por arriba, así que hay que recorrerla desde la base.
- La caída desde la ventana superior ya no es instantánea: el personaje cae con gravedad durante ~0,4 s, la cámara le sigue y aterriza en la calle conservando la posición de pantalla.
- El personaje tiene una sombra anclada al suelo para que la altura de la rampa se lea mejor.

Resultados de esta ejecución: `phaseK1_4` **81/0** (incluye recorrido real con entrada de movimiento, entrada lateral sin teletransporte y caída de más de 10 fotogramas), `phaseK1_3b` **25/0** y `tools/verify.ps1` **VERIFY: ALL PASS**. Informe: `reports/K1.4-V3-R7/REPORT.md`. Capturas inspeccionadas fuera de Git: `C:\Users\cerbe\AppData\Local\Temp\opencode\r8_ramp_mid.png`, `r8_ramp_down_mid.png`, `r8_fall_mid.png`, `r8_inside_ground.png` y `r8_outside.png`.

## CÓMO PROBARLO

Abre el proyecto en Godot 4.7.2 desde esta misma carpeta (o haz `git pull origin main` si usas otra copia), pulsa **F5** y elige **Nueva partida**. No toques la tecla **7**.

1. **¿Sí/No?** Entra en la casa por la puerta sur, ve a la base de la rampa y camina hasta arriba: ¿ves al personaje subir poco a poco, con la sombra quedándose abajo, y el cambio a la planta 1 solo al final?
2. **¿Sí/No?** Intenta entrar directamente en el tercer escalón desde un lado o desde arriba: ¿ya no te teletransporta y tienes que ir a la base para subir?
3. **¿Sí/No?** Desde la planta 1, recorre la rampa hacia abajo: ¿el personaje baja gradualmente y termina en la planta 0 sin salto?
4. **¿Sí/No?** Sal por la ventana de la planta superior: ¿ves una caída animada hasta la calle en lugar de aparecer de golpe en el suelo?
5. **¿Sí/No?** Pulsar `E` sobre la rampa sigue sin teletransportar y, al terminar la subida o bajada, no apareces desplazado en el plano.

Responde `OK V3` solo si las cinco son sí. Si falla alguna, indica el número y qué viste. No continúo con K1.5 antes de `OK V3`.

## Notas

- La caída ya está animada; no queda pendiente de una fase posterior.
- El interior se ve oscuro fuera del círculo de la linterna porque la iluminación de interiores es K1.5; no es un fallo de esta puerta.
- Las capturas de esta ejecución están en la carpeta temporal indicada; no se suben al repositorio.
