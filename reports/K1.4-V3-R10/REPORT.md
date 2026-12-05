# K1.4-V3-R10 — Escalera interior y cámara sin tirón al cambiar de planta

Fecha: 2026-12-05
Base: `36ab366` (K1.4-V3-R9)
Estado: **pendiente de validación visual del usuario**. No iniciar K1.5 antes de `OK V3`.

## Observaciones del usuario que originan R10

1. «La escalera se ve por fuera de la casa».
2. «Al bajar o subir pega un tirón al llegar al final de la escalera».

## Causa de los dos problemas

- **Escalera exterior:** cada planta dibuja su propia copia del tramo (`StairsUp` en planta 0 y `StairsDown` en planta 1). Ambas copias ocupan la misma posición de mundo, pero se dibujan en la banda `z` de su planta. Estando el jugador fuera, en planta 0, la copia de planta 1 quedaba en la banda alta (`z` efectivo ≈ 999) y se pintaba por encima de la fachada de planta 0 (`z = 0`). La copia de planta 0 sí quedaba oculta tras el muro. La captura de diagnóstico confirmó que ocultar `StairsDown` eliminaba la escalera de la fachada.
- **Tirón al final de la rampa:** el jugador se reparenta de un `YSortRoot` a otro al cambiar de planta. La `Camera2D` colgaba del jugador, así que también salía y volvía a entrar en el árbol; ese reenganche reinicia el suavizado de posición. Durante la rampa la cámara acumulaba un retraso vertical de unos 40 px y, al reparentar, el retraso se resolvía de golpe: la medición previa de esta tarea dio un salto de **41,07 px** al subir y **41,48 px** al bajar, frente a un paso normal de 6,65 px.

## Cambios

### Escalera interior (`stairs.gd`)

- `StairsVisual` nace oculto y solo se muestra cuando su propia planta está activa (`set_floor_active`).
- Fuera de la casa el jugador está en planta 0: se ve la copia baja (oculta tras la fachada) y la copia alta queda apagada. Al entrar en la planta 1 se invierte.
- Las dos copias son geométricamente idénticas en espacio de mundo, por lo que el intercambio al cambiar de planta no produce un salto de geometría.

### Cámara estable (`player.gd`, `floor_level.gd`)

- La cámara se separa del jugador al arrancar y se cuelga de su padre estable (el `YSortRoot` inicial). Como ya no se reparenta al cambiar de planta, su suavizado no se reinicia.
- El jugador la sigue a mano en `_process`: `global_position` del jugador + offset base + altura visual de la rampa/caída. `set_visual_height_offset()` deja de mover la cámara directamente.
- `FloorLevel._is_maskable_content()` excluye la cámara del fundido de mobiliario: no es contenido de la vivienda.
- Se retiró el interruptor temporal `CAPTURE_HIDE_STAIRS` que se usó para diagnosticar; el helper de captura vuelve a su interfaz anterior.

### Pruebas (`phaseK1_4_test.gd`)

Cinco comprobaciones nuevas:

- En planta 0 se ve la rampa baja y la alta está oculta.
- La cámara cuelga de un padre estable, no del jugador.
- Al subir se oculta la rampa baja y se muestra la alta.
- Tras el cambio de planta la cámara conserva el mismo padre.
- Al bajar se vuelve a mostrar la rampa baja y se oculta la alta.

## Resultados de esta ejecución

| Comprobación | Resultado |
|---|---|
| `phaseK1_4_test_runner` | **110 aprobadas, 0 fallidas** |
| `phaseK1_3b_test_runner` | **25 aprobadas, 0 fallidas** |
| `tools/verify.ps1` | **VERIFY: ALL PASS** |
| `main.tscn` headless, 1200 fotogramas | **exit 0**, sin errores de script |

### Continuidad de cámara medida con sonda temporal

Sonda fuera de Git, `--fixed-fps 60`, sin guardar PNG dentro del bucle (guardar imágenes alargaba algunos fotogramas y falseaba la medición):

| Tramo | Salto de cámara en el cambio | Paso normal del sprite |
|---|---|---|
| Subida | **4,75 px** | **6,65 px** |
| Bajada | **4,74 px** | **6,65 px** |

El máximo global de la sonda fue 8,72 px al subir y 8,09 px al bajar, ambos en el fotograma 3 de colocación inicial del jugador en la base de la rampa (teleport de la sonda), no en el cambio de planta. La cámara ya no resuelve ningún retraso acumulado de golpe.

## Evidencia visual (capturas reales, fuera de Git)

Guardadas en `C:\Users\cerbe\AppData\Local\Temp\opencode\`:

- `r12_final_outside_a.png` — fachada sur/frontal desde la calle: **sin escalera colgada**.
- `r12_final_outside_b.png` — fachada este: **sin escalera**.
- `r12_final_outside_c.png` — fachada norte, con tejado: **sin escalera**.
- `r12_final_floor1.png` — jugador en el rellano de planta 1: la escalera sigue visible dentro de la casa.
- `r12_final_ascent.png` — jugador a media subida: peldaños, jugador y fundido de plantas correctos.
- `r12_probe_clean2.log` — mediciones de continuidad de la cámara.

Capturas de diagnóstico previas: `r12_outside_house.png`, `r12_main_outside.png` (escalera en la fachada), `r12_outside_hide_down.png` (desaparece al ocultar la copia de planta 1).

## Limitaciones / no verificado

- La cámara queda colgada del `YSortRoot` de la planta inicial. Es estable en este mundo de dos plantas; si en el futuro ese nodo pudiera ocultarse, habría que moverla a un ancla propia del mundo. No ocurre con la visibilidad actual (solo se ocultan plantas por encima de la activa).
- La separación de 4,75 px en el cambio viene del 3 % final del tramo que se resuelve al pisar el rellano; es menor que un paso normal y no se percibe como tirón en la medición, pero la validación final es visual.
- La sonda de cámara es temporal y no se versiona. La prueba permanente comprueba el invariante estructural (padre estable), no el valor en píxeles.
- Sigue sin medirse el coste en la GPU/PC del usuario ni 60 FPS sostenidos.
- La validación final es visual y debe hacerla el usuario; los tests headless y las capturas no sustituyen esa puerta.
