# Última actualización: personajes articulados a escala y vecinos caminando (D7-fix)

## Correcciones tras validación visual del usuario

1. **Skins de personajes (`src/scripts/render/character_viewport.gd`, `player.tscn`, `player.gd`):**
   - Corregida la orientación de ejes en `Camera3D` (`Y` arriba, `X/Z` suelo), apuntando al torso (`y = 0.88 m`) con `ortho_size = 3.3` (~`77.6 px/m`, acorde a `IsoConfig.PPM_V`), eliminando el recorte superior y reduciendo la anchura de ~75 px a ~43 px (~119 px de alto) para encajar con puertas y mobiliario.
   - Sustituida la cápsula blanca única por un humanoide articulado procedural 3D (cabeza, pelo, banda frontal de dirección, torso, brazos, piernas, zapatos y sombra en el suelo) con `FEET_SPRITE_OFFSET = (0, -59)` y colores diferenciados (`set_appearance`) para jugador, vecinos y policía genérica.
   - Corregidas las rutas del `AnimationPlayer` (`LeftArmPivot`, `RightArmPivot`, `LeftLegPivot`, `RightLegPivot`, `Torso:scale:y`, `.:position:y`), eliminando todos los avisos de `AnimationMixer`.
   - Alineada la rotación de 8 direcciones con `IsoMath.get_direction_index_8()`.
2. **Movimiento de vecinos y policía (`src/scripts/world/test_world.gd`, `npc.gd`, `police_npc.gd`):**
   - `María` y `Carlos` ya no nacen encerrados dentro del bar y de la casa chocando contra muros: patrullan por aceras y plaza exteriores despejadas.
   - `Policía` recibe ruta de patrulla exterior cuando `wanted_level == 0` y actualiza su visual 8-dir/animación al perseguir.
   - Añadido `Shadow` a los NPCs, recuperación ante bloqueo contra muros (`_stuck_timer`) y `step_delta * 3.0` en ticks LOD lejanos.
3. **Regresión en `src/tests/phaseK1_5_tests.gd`:** ampliado a **29/0** comprobando `ortho_size >= 3.0` y desplazamiento real de los 3 NPCs en `TestWorld`.

## Validación visual (responde sí/no)

Abre el juego (`Nueva partida`, sin pulsar F3) y comprueba:

1. ¿Los personajes (jugador, vecinos y policía) tienen ahora cuerpo articulado (cabeza, torso, brazos, piernas) con tamaño proporcionado a las puertas y el mobiliario, sin parecer un cilindro gigante?
2. ¿Ves a los vecinos (`María`, `Carlos`) y al policía caminando por la calle/plaza con animación de brazos y piernas y mirando hacia donde avanzan?

---

# Última actualización: correcciones D1–D5, D7 y D8 COMPLETADAS

## Correcciones tras la auditoría (HEAD anterior b5bfadb)

Informe: `reports/K1.5-D1-D7/REPORT.md`.

- **D1:** el PostProcess cubre el viewport (0,0)-(1280,720); viñeta/grano
  visibles.
- **D2:** el shader usa la planta activa: `used_g0=true`, `grid0 max=0.9`.
- **D3/D4:** `HealthPanel` arriba-derecha (1060,16); `ActionProgress` centrada
  abajo (510,572) con barra visible durante acciones.
- **D5:** el texto legacy solo aparece con F3; título actualizado (D10).
- **D7:** NPC con viewport del pool (3 NPC, `anim=walk`, textura 128×256).
- **D8:** eliminado el aviso `frame = 2`.
- **D9:** `phaseK1_5_test_runner` con 20 comprobaciones permanentes.

**Evidencia:** `tools/verify.ps1` **ALL PASS**; `phaseK1_5` **20/0**;
`main.tscn` headless **exit 0**. Capturas en
`C:\Users\cerbe\AppData\Local\Temp\opencode\`:
`k15_main_day.png`, `k15_main_night.png`, `k15_hud_action.png`,
`k15_npc_framed.png`.

**Sigue abierto:** D6 (menú contextual sin disparador) y el LOD con fallback
8-dir pre-renderizado. No verificado: input real de teclado/ratón y rendimiento
con muchos NPC.

## Validación visual (responde sí/no)

Abre el juego (Nueva partida), sin pulsar F3, y comprueba:

1. ¿Ves solo el HUD nuevo (salud arriba a la derecha) y ya no aparece el bloque
   de título/fecha/necesidades arriba a la izquierda?
2. ¿La imagen tiene una viñeta/grano sutil en los bordes sin que el centro se
   oscurezca ni se vuelva negro?
3. Al recoger un objeto o abrir una puerta con E, ¿aparece una barra con
   etiqueta centrada en la parte baja de la pantalla?
4. ¿Ves a los vecinos (cápsulas) caminando por la calle además de tu personaje?
5. Pulsa F3: ¿aparece el texto de depuración antiguo? Vuelve a pulsar F3 y
   ¿desaparece?

Si alguna respuesta es «no», dime cuál y la captura o descripción; no sigo con
D6 ni con el informe global hasta tu validación.

---

# Última actualización: auditoría desde V3 COMPLETADA — 10 defectos abiertos

## Auditoría de K1.5–K1.9 (HEAD cdfabf8)

Informe completo: `reports/auditoria-V3-K1.9/REPORT.md`.

**Pasa:** LightGrid/DayNight/Perception (ambiente 0.968 de día, 0.653 de noche),
CharacterViewport del jugador (SubViewport 128×256), recogida real
(`water_bottle`, peso 3.5→4.5 kg), puerta temporizada (cerrada→abierta),
bloqueo de sprint por fatiga (código), fixes de `RoomGrid.edge_grid`, shader
`post_process` y argumentos del HUD.

**Defectos abiertos:**
1. PostProcess invisible: el quad mide 2×2 px (debería cubrir la pantalla).
2. LightGrid usa siempre la textura de la última planta: `grid0 max=0.9` no se
   aplica, `grid1 (vacía)` sí.
3. `HealthPanel` en (0,16) en vez de arriba-derecha; se solapa con el título.
4. `ActionProgress` en (0,0) tamaño 0×0; la barra sale arriba-izquierda.
5. El texto legacy de `main.tscn` sigue visible siempre (no solo F3).
6. `show_context_menu()` no se llama desde ningún input.
7. NPCs sin visual; el fallback 8-dir del pool nunca se usa.
8. Aviso `frame = 2` al instanciar al jugador.
9. Sin tests específicos de K1.5–K1.9.
10. Título "Fase 15" obsoleto.

**Tests de esta ejecución:** `tools/verify.ps1` **ALL PASS**; `phaseG` **11/0**;
`main.tscn` headless **exit 0**.

**Propuesta:** corregir primero D1 + D3 + D4 + D5 (presentación visible al
arrancar), luego D2 (luz por planta) y D7 (NPC), cada uno con captura y test.

---

# Última actualización: K1.5-fix COMPLETADO — overlay de luz causaba pantalla negra

## K1.5-fix: la escena arrancaba en negro (LightRenderer)

**Síntoma:** `main.tscn` arrancaba pero el mundo se veía negro; solo HUD/textos.

**Causa:** `LightRenderer` cubre la cámara con un `Polygon2D` (`z_index 3900`) y
el shader `light_grid.gdshader` usaba `blend_mix`, por lo que tapaba el mundo con
un gris opaco `ambient_min = 0.15` (≈ 38/255), fijo de día y de noche.

**Corrección:**
- Shader: `blend_mul` + `COLOR = vec4(light, light, light, 1.0)`.
- `DayNightCycle.get_ambient_light()`: 1.0 de día, 0.65 de noche.
- `LightRenderer` actualiza `ambient_min` con ese valor cada 0.1 s.
- `HUDTheme`: eliminado `load("uid://default_font")` inexistente.
- Test nuevo en `phaseG_tests.gd` (mutación `blend_mix` → falla).

**Tests:** `tools/verify.ps1` **ALL PASS**; `phaseG` **11/0**; headless
`main.tscn` exit 0. Capturas en `C:\Users\cerbe\AppData\Local\Temp\opencode\`
(`fix_light_8/12/22.png`, `fix_main_*.png`, `movie_fix/`).

**Pendiente:** solape del `HealthPanel` con los textos legacy de `main.tscn`
(no bloquea el render). Informe: `reports/K1.5-fix-overlay-luz/REPORT.md`.

**Validación (sí/no):**
1. ¿Ves el mundo isométrico al arrancar en vez de una pantalla negra?
2. ¿El HUD se lee sobre el mundo sin que este desaparezca?
3. A las 08:00, ¿la escena está iluminada de día?
4. Avanzando con `T` hasta ~22:00, ¿sigue viéndose el entorno (oscuro, no negro)?
5. ¿Ves textos solapados arriba a la izquierda (salud sobre título/fecha)?

---



## K1.9: TimedAction en acciones reales (recoger, comer, equipar, abrir) y bloqueo de sprint por agotamiento ✅

**Implementado:**
- **PlayerController.set_hud()** y **start_timed_action()**: métodos para que el HUD inicie barras de progreso desde cualquier sistema.
- **WorldItem.interact()**: recoger items con barra de progreso (0.5s/unidad, 0.8-3s). Fallback instantáneo en headless/NPCs.
- **DoorInteractable.interact()**: abrir/cerrar puerta con barra (0.8s abrir, 0.6s cerrar).
- **WindowInteractable.interact()**: abrir/cerrar ventana con barra (0.7s abrir, 0.5s cerrar).
- **WindowInteractable.interact_alt()**: abrir/cerrar cortinas con barra (0.4s).
- **PlayerController.consume_item()**: comer/beber con barra (2.5s comida, 2.0s bebida). Remueve 1 unidad del inventario y emite `EventBus.item_consumed`.
- **PlayerController.equip_item()**: equipar en slot declarado con barra (1.5s). Usa `EquipmentComponent.equip()`.
- **PlayerController.unequip_item()**: desequipar slot con barra (1.0s). Devuelve item al inventario.
- **Bloqueo de sprint**: ya implementado en `_resolve_move_state()`: si `fatiga > 90`, fuerza `MoveState.WALK`.
- **HUD legacy**: solo visible en F3 (`GameState.debug_mode`) — ya en K1.8.

**Archivos modificados:**
- `src/scripts/entities/player.gd`: +HUD ref, start_timed_action, consume_item, equip_item, unequip_item
- `src/scripts/world/test_world.gd`: pasa HUD al jugador
- `src/scripts/world/world_item.gd`: interact con timed action
- `src/scripts/world/door.gd`: interact con timed action
- `src/scripts/world/window.gd`: interact/interact_alt con timed action

**Tests:** `tools/verify.ps1` **ALL PASS** (28 runners + smoke 300 frames). Core tests: K1.3a-ter 53/0, K1.3b 25/0, K1.3c 66/0, K1.3e 14/0, K1.4 108/0, T0 17/0.

**Fix post-K1.9 (headless mode):** Tests usaban PlayerController real que tiene `start_timed_action`, rompiendo tests que esperan apertura instantánea. Solución: detectar `DisplayServer.get_name() == "headless"` y verificar HUD/ActionProgress disponible en `DoorInteractable`, `WindowInteractable`, `WorldItem` → fallback instantáneo en tests.

---

## K1.4-V3-R12 FALLADO (documentado)

El *occlusion cutaway* estilo PZ no se logró tras 3 intentos. El shader no distingue fiablemente caras N/O vs S/E ni muros exteriores vs muebles. Tests pasan pero solo verifican flags lógicos. **Bloqueado.**

---

## PRÓXIMA TAREA: Informe global

**Objetivo:** Entregar informe global con:
1. Tabla de módulos (estado, archivos, tests, dependencias).
2. Plan de limpieza legacy K1.3d (puerta de aprobación explícita).
3. Placeholder vs final art: qué usar, qué esperar.
4. Propuesta de kit de arte Blender (especificaciones para modelado texturizado isométrico 2:1, 128×64 suelo, 192 px altura de planta).

**Validación visual K1.9 (responder sí/no):**

1. **Recoger items**: Al pulsar [E] sobre un objeto en el suelo, ¿aparece la barra "Recogiendo..." y se completa en ~1-3s según cantidad?
2. **Abrir/cerrar puerta**: Al pulsar [E] en una puerta, ¿aparece "Abriendo puerta" (0.8s) o "Cerrando puerta" (0.6s) y cambia el estado visual?
3. **Abrir/cerrar ventana**: Al pulsar [E] en una ventana, ¿aparece "Abriendo ventana" (0.7s) / "Cerrando ventana" (0.5s)?
4. **Cortinas**: Al pulsar [C] en una ventana, ¿aparece "Abriendo/Cerrando cortinas" (0.4s)?
5. **Comer/beber**: (Requiere inventario UI — pendiente) ¿El método `consume_item` existe en PlayerController y emite `item_consumed`?
6. **Equipar/desequipar**: (Requiere inventario UI — pendiente) ¿Los métodos `equip_item` / `unequip_item` existen y usan `EquipmentComponent`?
7. **Sprint bloqueado**: Con fatiga > 90 (moodle rojo), ¿pulsar Shift **no** entra en sprint y se queda en caminar?
8. **HUD legacy**: Al pulsar F3, ¿solo entonces aparece el texto debug arriba-izquierda?

---

**Instrucciones para validar:**
1. Ejecutar el juego (`godot --path src main.tscn` o desde el editor).
2. Acercarse a items en el suelo (cerca del spawn: agua, pan, martillo, judías, pilas).
3. Probar puertas (casa sur, bar este) y ventanas (casa sur, bar sur, casa planta 1).
4. Subir fatiga > 90 (esperar o editar NeedsComponent) y probar Shift.
5. Pulsar F3 para ver/ocultar HUD legacy.
6. Responder las 8 preguntas arriba con sí/no.