# Auditoría desde V3: K1.4-V3 → K1.9 + fix de pantalla negra

Fecha: 2026-12-06
HEAD auditado: `cdfabf8` (`K1.5-fix: el overlay de luz multiplica la escena`)
Alcance: todo lo entregado después de R12 (`29016c7..HEAD`), más las
correcciones posteriores (`7195014`, `7365326`, `512e2bd`, `de2396d`) y el fix
de hoy.

> **Estado posterior:** el usuario aprobó corregir D1–D5, D2 y D7, más tests.
> Ya están corregidos D1, D2, D3, D4, D5, D7, D8 y D9 (parcial); D10 también.
> Sigue abierto D6. Detalle y evidencia: `reports/K1.5-D1-D7/REPORT.md`.

## Método

- Historial y documentación: `git log 29016c7..HEAD`, `docs/overhaul/STATE.md`,
  `reports/LATEST.md` y los mensajes de cada commit.
- Verificación automática: `tools/verify.ps1` y arranque headless de
  `main.tscn`.
- Sonda de ejecución real (no headless) sobre `main.tscn`: instancia la escena,
  imprime posiciones/tamaños de los nodos y guarda capturas. Los registros
  completos están en `C:\Users\cerbe\AppData\Local\Temp\opencode\audit_diag5.log`;
  la sonda temporal se borró del repo.
- Motor: Godot 4.7.2 stable, Forward+, Windows.

## Resultado por entrega

| Entrega | Qué se afirmó | Estado | Evidencia de esta ejecución |
|---|---|---|---|
| K1.5 | LightGrid + DayNight + Perception conectados | **PARCIAL** | `ambient_min` pasa de 0.968 (08:00) a 0.653 (22:00); velo de percepción con `darkness=0.105` de día y `0.489` de noche. Pero el shader de luz usa siempre la textura de la última planta (ver D2). |
| K1.5 | Retirado `AmbientGlow` | **PASA** | 0 referencias en `src/`. |
| K1.6 | CharacterViewport del jugador (3D→2D) | **PASA** | `CharacterSprite` usa `ViewportTexture` 128×256 de un `SubViewport` del pool; la cápsula se ve en las capturas. |
| K1.6 | NPCs con sprites de respaldo 8-dir | **NO** | `NPC` no tiene ningún hijo visual (solo `CollisionShape2D`); `pre_render_all_fallbacks()` y `get_fallback_sprite()` no se llaman desde ningún sitio. |
| K1.7 | PostProcess (viñeta, grano, grading, bloom) | **NO visible** | `PostProcessOverlay` es un quad de 2×2 px en (0,0) con viewport 1280×720. Al forzarlo a pantalla completa el shader sí produce viñeta/grano (captura `audit_pp_forced.png`). |
| K1.8 | HUD nuevo (Moodle, Health, ContextMenu, ActionProgress) | **PARCIAL** | Los nodos existen y se bindean; `HealthPanel` queda en (0,16) en vez de arriba-derecha; `ActionProgress` en (0,0) con tamaño 0; el menú contextual no se dispara desde ningún input del juego. |
| K1.8 | Texto legacy solo en F3 | **NO** | `TitleLabel`, `ClockLabel`, `StatusLabel`, `NeedsLabel` y `ControlsLabel` de `main.tscn` siguen visibles siempre; solo `DebugLabel` depende de F3. |
| K1.9 | Acciones temporizadas reales | **PASA (lógica)** | Recoger `water_bottle`: peso 3.5→4.5 kg y el nodo se libera; puerta: `is_open` false→true tras la barra. La barra se dibuja en (0,0), no centrada (D4). |
| K1.9 | Sprint bloqueado con fatiga > 90 | **PASA (código)** | `player.gd:322-326`: con `fatigue > 90` devuelve `walk_speed`. No se ha probado con input real en esta ejecución. |
| Post-K1.9 | `RoomGrid.edge_grid` para LightRenderer | **PASA** | La propiedad existe y se asigna en `compute_from_edge_grid`; `verify` completo pasa. |
| Post-K1.9 | Shader PostProcess con `hint_screen_texture` | **PASA (compila)** | Sin errores de shader en los arranques; el problema es la geometría del quad (D1). |
| Post-K1.9 | HUD acepta argumentos de Needs/BodyHealth | **PASA** | Los handlers tienen parámetros opcionales; el log ya no muestra "expected 0 arguments". |
| Post-K1.9 | CharacterViewport setup/animation | **PASA** | Textura válida y sin errores de animación; queda el aviso de `frame = 2` (D8). |
| Hoy | Pantalla negra corregida | **PASA** | `verify` ALL PASS, headless exit 0, capturas de calle/interior/planta 1 y horas 08/12/22. |

## Defectos abiertos (por severidad)

1. **D1 · PostProcess invisible (K1.7).** `post_process.gd::_build_overlay()`
   crea el polígono `[(-1,-1)..(1,1)]` en un `CanvasLayer`; son 2×2 px en el
   origen. No hay viñeta, grano ni grading en el juego. El shader funciona
   cuando el quad cubre la pantalla.
2. **D2 · La luz local del LightGrid no llega al shader (K1.5).**
   `light_renderer.gd::_update_light()` recorre las plantas y asigna
   `light_texture` en cada iteración; gana la última (planta 1, vacía). Sonda a
   las 22:00: `grid0 max=0.9` (farolas) pero `grid1 max=0.0` y
   `usada=true` para la textura de la planta 1. Las farolas se ven por su
   `PointLight2D`, no por el LightGrid.
3. **D3 · HUD superior izquierdo ilegible (K1.8).**
   `HealthPanel` debería anclarse arriba-derecha; en ejecución está en
   `pos=(0,16)` y se dibuja encima de título/fecha/necesidades. `MoodlePanel`
   está en (16,16) con tamaño 0×0 (sin moodles activos).
4. **D4 · Barra de acción en la esquina (K1.8/K1.9).**
   `ActionProgress` está en `pos=(0,0)` y `size=(0,0)`; la barra aparece arriba
   a la izquierda en lugar de centro-abajo (captura `audit_hud.png`).
5. **D5 · Textos legacy siempre visibles (K1.8).** Contradice el estado
   documentado; `main.tscn` sigue pintando el bloque de texto antiguo.
6. **D6 · Menú contextual sin disparador (K1.8).** `HUD.show_context_menu()` no
   se llama desde ningún input/acción del jugador.
7. **D7 · NPCs invisibles (K1.6).** Sin sprite ni viewport; además el fallback
   del pool nunca se usa. El mundo no muestra viandantes aunque existan y se
   muevan.
8. **D8 · Aviso `frame = 2` al instanciar al jugador.** `player.tscn` deja
   `frame = 2` en un `Sprite2D` sin frames; el log imprime
   `Index p_frame = 2 is out of bounds`. No impide jugar.
9. **D9 · Sin tests específicos de K1.5–K1.9.** `phaseG` cubre LightGrid/FOV y
   ahora el blend del overlay; no hay tests de PostProcess, HUD, viewports ni
   acciones temporizadas. R12 tenía 129 tests pero solo de flags lógicos.
10. **D10 · Título obsoleto.** El HUD sigue diciendo "Fase 15 (Mapa y
    Optimizacion)".

## Verificación automática

- `tools/verify.ps1`: **VERIFY: ALL PASS** (28 runners + smoke de 300 frames).
- `phaseG_test_runner`: **11/0** (incluye la regresión del blend de luz).
- `main.tscn` headless (`--quit-after 600`): **exit 0**; ya sin el
  `Invalid UID` de `hud_theme.gd`.

## Capturas de referencia

En `C:\Users\cerbe\AppData\Local\Temp\opencode\`:

- `audit_hud.png`: HUD con `HealthPanel` y `ActionProgress` superpuestos arriba
  a la izquierda.
- `audit_pp_forced.png`: shader de post-proceso cuando el quad cubre la
  pantalla (viñeta/grano visibles).
- `audit_night_hourchanged.png`: noche a las 22:01 con `hour_changed` emitido;
  se ven los charcos cálidos de las farolas (`PointLight2D`).
- `fix_main_*.png`, `fix_light_8/12/22.png`: mundo visible tras el fix.

## Recomendación de siguiente paso

Corregir en un solo paso la UI visible (D3, D4, D5) y el PostProcess (D1),
porque son defectos de presentación que el usuario ve al arrancar; después el
reparto de luz por planta (D2) y los NPC (D7). Cada uno con captura y test.

## No verificado

- Input real de teclado/ratón (sprint, menú contextual, acciones E/C) más allá
  de las llamadas directas de la sonda.
- Comportamiento de los NPC en movimiento (existen y patrullan, pero no se
  dibujan).
- Rendimiento real con muchos NPC/vehículos; solo smoke de 300 frames.
- El proyecto en el editor del usuario (hay un Godot con `--editor` abierto
  desde ayer sobre `src/`).
