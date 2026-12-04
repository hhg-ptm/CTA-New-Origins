# K1.4-V3-R9 — Fundido en ambas plantas y visión dependiente del día/noche

Fecha: 2026-12-04
Base: `dfdcb02` (K1.4-V3-R8)
Estado: **pendiente de validación visual del usuario**. No iniciar K1.5 antes de `OK V3`.

## Observaciones del usuario que originan R9

1. «La parte de arriba va apareciendo poco a poco pero la parte de abajo no, se tiene que aplicar en las dos».
2. «El tema de la visión, parece ser de noche todo el rato».
3. Petición explícita de investigar cómo lo hace Project Zomboid para igualar el efecto.

La referencia a Project Zomboid es **solo visual y de comportamiento**. Se consultaron capturas públicas de su ficha de Steam para comparar día/noche; no se ha copiado código, Lua, configuración, arte ni recursos de ese juego. La implementación sigue siendo original.

## Causa de los dos problemas

- **Visión:** `perception_darkness.gdshader` aplicaba un velo negro fijo de `0.88` sin mirar la hora. A las 08:00 el mundo ya parecía noche.
- **Plantas:** `FloorManager._update_climb_reveal()` solo fundía la planta de destino al subir y, al bajar, dejaba la planta inferior intacta. Además, la planta 0 comparte capa de suelo con toda la calle, así que fundir la capa entera habría borrado la ciudad.

## Cambios

### Visión día/noche (`perception_system.gd`, `perception_darkness.gdshader`)

- El velo se calcula con la luminancia real de `DayNightCycle`:
  - día: `day_darkness = 0.10` (el mundo se ve completo; el cono casi no se nota);
  - noche: `night_darkness = 0.50` (oscurece, pero no borra el mundo).
- `DayNightCycle` se registra en el grupo `day_night_cycle` para que la percepción lo localice sin acoplarse a la escena.
- El shader mantiene un círculo suave alrededor del personaje (`near_radius = 110 px`) y un borde suavizado, en lugar de un cono negro duro.
- La memoria sigue funcionando: lo visto se recuerda y luego se funde; de día la diferencia es sutil, de noche es la que da lectura al entorno.
- `CAPTURE_HOUR` permite fijar una hora determinista en las capturas y comparar día/noche con la misma cámara.

### Fundido simétrico de plantas (`floor_manager.gd`, `floor_level.gd`, shaders)

- `_update_climb_reveal()` calcula ahora **planta de origen y de destino**:
  - al subir: la superior entra (`reveal`) y la inferior sale (`1 - reveal`);
  - al bajar: la inferior entra (`reveal`) y la superior sale (`1 - reveal`).
- `FloorLevel.set_climb_transition(valor, huella)` aplica el fundido solo dentro de la huella de la vivienda. En la planta 0 la calle, la plaza y las casas vecinas quedan intactas.
- `ground_macro.gdshader` y `wall_cutaway.gdshader` reciben la máscara isométrica de la huella (`climb_min/max`, origen y tamaño de celda).
- El mobiliario, puertas y ventanas de dentro de la vivienda también se funden. Se recorren los hijos directos de `YSortRoot`, se excluyen jugador, escalera y capas de muro (cuyo alfa ya lo lleva el shader), y solo se atenúan los que caen dentro de la huella. Los objetos de la calle conservan su alfa.
- Si no se encuentra una `InteriorZone` para la escalera, se usa una huella de emergencia de 9×9 celdas alrededor del jugador: nunca se funde la capa de suelo completa.
- Al terminar el tránsito, ambas plantas vuelven a alfa 1 y se restauran los alfas originales del mobiliario.

### Pruebas (`phaseK1_4_test.gd`, `_capture_v3.gd`)

- Nuevas comprobaciones: fundido de la planta baja al subir y al bajar, máscara de vivienda, fundido del mobiliario interior, calle intacta, velo leve de día y velo nocturno sin borrar el mundo.
- La comprobación de revelación espera también fotogramas de `_process`; antes dependía del orden entre física y proceso y podía ser intermitente.
- El helper de captura documenta `CAPTURE_HOUR`, `CAPTURE_MAIN`, `CAPTURE_NO_PERCEPTION`, `CAPTURE_RAMP_ENTRY`, `CAPTURE_RAMP_PROGRESS`, `CAPTURE_REVEAL` y `CAPTURE_REVEAL_FLOOR`.

## Resultados de esta ejecución

| Comprobación | Resultado |
|---|---|
| `phaseK1_4_test_runner` | **105 aprobadas, 0 fallidas** |
| `phaseK1_3b_test_runner` | **25 aprobadas, 0 fallidas** |
| `tools/verify.ps1` | **VERIFY: ALL PASS** (26 runners + smoke de menú) |
| `main.tscn` headless, 600 fotogramas | **exit 0**, sin errores de script |

## Evidencia visual (capturas reales, fuera de Git)

Guardadas en `C:\Users\cerbe\AppData\Local\Temp\opencode\`:

- `r11_main_ascent_050b.png` — **escena real `main.tscn` con HUD**, mediodía, jugador a media subida (`h=-96.0`). La planta 0 está al `0.60`, la planta 1 al `0.40`, la máscara está activa y la calle sigue visible. El mundo se ve iluminado, no nocturno.
- `r11_ascend_050c.png` — subida a media rampa sin HUD: crossfade de ambas plantas, mobiliario interior atenuado y farola/objetos de calle intactos.
- `r11_descend_050b.png` — bajada a media rampa (`h=+96.0`): la planta 0 entra al `0.40` y la planta 1 sale al `0.60`; el jugador sigue en planta 1 y no cae por el hueco.
- `r11_reveal_f0_00b.png`, `r11_reveal_f0_05b.png`, `r11_reveal_f0_10b.png` — misma cámara y mismo punto del tramo, solo cambia el alfa de la planta 0 (`0.00`, `0.50`, `1.00`): la vivienda se funde, la calle y la farola permanecen.
- `r11_reveal_f1_050b.png` — planta 1 al `0.50` con la máscara de vivienda activa.
- `r11_day_0800b.png` — 08:00, velo `0.105`: mundo plenamente visible (antes parecía noche).
- `r11_night_2200b.png` — 22:00, velo `0.489`: escena oscura pero legible, con círculo suave alrededor del personaje y sin cono negro duro.

## Limitaciones / no verificado

- Todavía no hay farolas con charcos de luz cálida como en la referencia nocturna de PZ; eso corresponde a la iluminación de interiores/exteriores de K1.5. La noche actual usa oscuridad ambiental azulada más el círculo suave del personaje.
- El fundido es alfa por planta/objeto, no un portal o volumen de oclusión real.
- La máscara se recalcula a 10 Hz en GDScript sobre `136×136`; no se ha medido el coste en la GPU/PC del usuario ni se afirman 60 FPS.
- La huella del fundido usa la `InteriorZone` de la vivienda. Para edificios sin zona se usa un rectángulo de emergencia alrededor del jugador, no la silueta exacta.
- La validación final es visual y debe hacerla el usuario; los tests headless y las capturas no sustituyen esa puerta.
