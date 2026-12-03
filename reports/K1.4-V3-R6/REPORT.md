# K1.4-V3-R6 — Rampa física, cutaway solo interior y suelo de planta 1

Fecha: 2026-12-03
Base: `430e376` (main del fork)
Estado: **superado por K1.4-V3-R7** (`reports/K1.4-V3-R7/REPORT.md`), que añade la subida gradual y la caída animada. No iniciar K1.5 antes de `OK V3`.

## Observaciones del usuario que originan R6

1. El suelo de la segunda planta seguía pareciendo invisible.
2. El difuminado de paredes para no tapar al jugador era insuficiente.
3. Las escaleras debían recorrerse físicamente, sin pulsar `[E]`.
4. El cutaway no debía activarse desde fuera.
5. La caída instantánea se acepta como resultado; su animación queda para una fase posterior.

## Causas y cambios

### Suelo de la planta 1

La banda `z` por planta ya existía en `430e376`, pero R6 la consolida y la cubre con aserciones: `FloorLevel` usa `floor_index * IsoConfig.FLOOR_Z_STRIDE`, el suelo queda en `banda - 1` y el contenido (muros, muebles, jugador) en `banda`. Así los muros de 192 px de la planta baja no pueden tapar el suelo de la planta 1.

### Escaleras físicas (`src/scripts/world/stairs.gd`)

- `StairsInteractable` deja de ser un interactable de `[E]`: el área de detección cubre una rampa de varias celdas (`exit_offset`, `corridor_width`) y detecta al jugador por capa 2.
- `interact()` es un no-op y `get_prompt_text()` devuelve vacío: pulsar `E` ya no teletransporta.
- El cambio de planta se dispara en `_physics_process` cuando el jugador llega al extremo (`arrival_radius`). Se recupera el solape con `overlaps_body()` para no perder el cruce si `body_exited` llega antes.
- El destino usa la posición global actual del jugador: `switch_player_to_floor` compensa la altura de la planta y la posición **local** se conserva, sin salto en el plano.

### Mundo de prueba (`src/scripts/world/test_world.gd`)

- Rampa de tres celdas: entrada `(2,-2)`, salida `(2,-4)`; se pintan escalones en ambas plantas.
- Las tres celdas de la rampa se reservan para que `InteriorGenerator` no coloque sofá/mesa encima.

### Cutaway (`floor_level.gd`, `floor_manager.gd`)

- `FloorLevel` guarda `_cutaway_enabled` y expone `set_cutaway_enabled()`.
- `FloorManager._refresh_interior_visibility()` lo activa **solo** cuando hay una zona interior ocupada en la planta activa; fuera del edificio lo apaga en todas las plantas.
- `set_active_floor` ya no fuerza el cutaway: aplica `_is_active_floor and _cutaway_enabled`.

## Resultados de esta ejecución

| Comprobación | Resultado |
|---|---|
| `phaseK1_4_test_runner` | **67 aprobadas, 0 fallidas** |
| `phaseK1_3b_test_runner` | **25 aprobadas, 0 fallidas** |
| `phaseK1_3a_ter_test_runner` | **53 aprobadas, 0 fallidas** |
| `tools/verify.ps1` | **26 runners + smoke de menú de 300 fotogramas — VERIFY: ALL PASS** |

Las 14 aserciones nuevas de K1.4 cubren: cutaway apagado fuera y activo dentro; existencia de ambas rampas; `E` sin teletransporte; tramo intermedio; subida y bajada; conservación de `player.position` local; no caída al cruzar el extremo; y **recorrido real con `Input.action_press`** en los dos sentidos.

## Evidencia visual (capturas reales, fuera de Git)

Guardadas en `C:\Users\cerbe\AppData\Local\Temp\opencode\`:

- `r6_outside.png` — exterior: muros completos, sin fundido; casa de dos plantas con tejado apoyado y bar de una planta.
- `r6_inside_ground.png` — planta baja: cutaway activo, paredes delanteras fundidas, escalera y habitación visibles; planta 1 oculta.
- `r6_upstairs.png` — planta 1: el suelo superior se ve (no es un agujero negro), escalones azules de bajada y contenido de la planta; el tejado de la casa sigue oculto y el del bar visible (`f0_roof_a=1.00`).
- `r6_stairs_mid.png` — tramo medio de la rampa en planta baja: escalones amarillos visibles y paredes delanteras fundidas.
- `r6_bar.png` — interior del bar: solo se funde su tejado; la casa vecina conserva planta y tejado.

## Limitaciones / no verificado

- La animación de caída instantánea queda pendiente por decisión del usuario; el resultado funcional (caer y aterrizar) ya está aceptado.
- No se ha medido rendimiento ni se ha probado en la GPU/PC del usuario; las capturas son de este entorno.
- La iluminación de interiores es K1.5: el interior se ve oscuro fuera del círculo de la linterna y no es una regresión de V3.
- El modo legacy (tecla 7) mantiene muros de 128 px y se conserva solo como comparación.
- La validación final es visual y la debe hacer el usuario; los tests headless no sustituyen esa puerta.
