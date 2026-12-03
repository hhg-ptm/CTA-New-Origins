# K1.4-V3-R7 — Rampa gradual, entrada física y caída animada

Fecha: 2026-12-03
Base: `9bb0a1d` (K1.4-V3-R6)
Estado: **pendiente de validación visual del usuario**. No iniciar K1.5 antes de `OK V3`.

## Observaciones del usuario que originan R7

1. Entrar directamente en el tercer escalón de la rampa teletransportaba arriba; debía subirse poco a poco.
2. La caída desde la ventana de la planta superior seguía siendo instantánea; debía verse como una caída normal.

La referencia a los mods de Project Zomboid se usa solo como idea de comportamiento. No se ha copiado código, Lua, configuración ni recursos de ese juego.

## Cambios

### Altura visual del jugador (`player.gd`, `player.tscn`)

- `set_visual_height_offset(offset)` desplaza **solo** sprite, cono de visión, linterna, luz ambiental y cámara. El `CharacterBody2D` y su celda/planta lógica no se mueven.
- La sombra es un `Polygon2D` anclado al plano; se encoge y atenúa al ganar altura para que el personaje no parezca flotar sin referencia.
- `set_movement_locked()` permite bloquear el control durante una caída sin congelar la animación.

### Rampa gradual (`stairs.gd`)

- La altura visual es proporcional al avance por el tramo: `height = signo * progreso * 192 px`, con signo negativo al subir y positivo al bajar.
- El cambio de planta se dispara al **97 %** del tramo, no al entrar en la celda final. Así se completa la subida antes de cambiar.
- Entrada válida solo si el jugador aparece en el primer 35 % del tramo. Si entra directamente en el tercer escalón, no se aplica altura ni se cambia de planta.
- Raíles físicos a ambos lados y un tope 28 px más allá de la salida obligan a entrar por la base. Se desactivan en plantas inactivas para no bloquear al jugador que camina por la misma posición en otra planta.
- `[E]` sigue siendo un no-op.

### Caída animada (`floor_manager.gd`)

- `fall_gravity_px = 2400` (≈0,4 s por planta de 192 px).
- Al pisar una celda sin suelo en planta superior: se bloquea el movimiento y comienza el descenso visual.
- El sprite, las luces y la cámara bajan con gravedad hasta el suelo. Al terminar, `switch_player_to_floor` compensa la altura de planta y reinicia el offset en el mismo fotograma, sin salto de pantalla.
- Se conservan el aviso, el ruido, el daño y la reducción de velocidad al aterrizar.
- `is_falling()` y `get_fall_height()` quedan expuestos para pruebas y depuración.

### Pruebas (`phaseK1_4_test.gd`, `_capture_v3.gd`)

- La suite comprueba ahora altura negativa a media subida, altura positiva a media bajada, entrada directa en el tercer escalón sin teletransporte y `[E]` sin efecto.
- La caída se valida con más de 10 fotogramas, altura visual intermedia mayor de 20 px, planta final 0 y offset 0 al aterrizar.
- El helper de captura admite `CAPTURE_RAMP_ENTRY` (entrar por la base y colocarse a media rampa) y `CAPTURE_FALL=1` (capturar a mitad de caída).

## Resultados de esta ejecución

| Comprobación | Resultado |
|---|---|
| `phaseK1_4_test_runner` | **81 aprobadas, 0 fallidas** |
| `phaseK1_3b_test_runner` | **25 aprobadas, 0 fallidas** |
| `tools/verify.ps1` | **VERIFY: ALL PASS** (incluye K1.3a-ter, K1.3c, K1.3e y smoke de menú) |

## Evidencia visual (capturas reales, fuera de Git)

Guardadas en `C:\Users\cerbe\AppData\Local\Temp\opencode\`:

- `r8_ramp_mid.png` — planta 0, media subida: el jugador está elevado (altura registrada `h=-96.0`) y la sombra queda abajo.
- `r8_ramp_down_mid.png` — planta 1, media bajada: el jugador desciende (altura registrada `h=96.0`).
- `r8_fall_mid.png` — caída desde la ventana superior a mitad de animación (`h=85.3`, `falling=true`): el personaje está en el aire, no en el suelo.
- `r8_inside_ground.png` — cutaway activo dentro de la casa, sin regresión.
- `r8_outside.png` — muros completos fuera, sin cutaway.

## Limitaciones / no verificado

- La altura de rampa es una aproximación 2D: no hay geometría 3D real de escalones; se simula con offset visual y sombra.
- No se ha medido rendimiento ni se ha probado en la GPU/PC del usuario.
- La iluminación de interiores es K1.5; el interior oscuro fuera de la linterna no es una regresión de V3.
- La validación final es visual y la debe hacer el usuario; los tests headless no sustituyen esa puerta.
