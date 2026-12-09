# Estado del overhaul visual

## Tarea actual

**K1.5-D12 — Cutaway de edificios estilo Project Zomboid** —
**CASI CONSEGUIDO (2026-12-09), pendiente de matizar y mejorar.** El usuario dio
por buena la base («déjalo así por ahora… hay que matizarlo y mejorarlo») y pidió
cerrar la puerta sin más cambios hasta decidir la siguiente tarea.

Sustituye a K1.5-D11 (la casa desaparecía entera y solo se veía suelo), rechazado
por el usuario. Ahora, al quedar detrás de una casa o del bar, se oculta el
**tejado** y las **plantas superiores** del edificio oclusor, y los **muros se
cortan** por encima de la línea de los pies del jugador (uniform `slice_cut_y`).
Se conservan el suelo, el mobiliario y el zócalo de los muros: la casa sigue
viéndose como casa y el jugador aparece detrás. El corte es duro, sin fundido.
Clave técnica: las piezas de muro se extruyen hacia arriba, así que sus píxeles
altos caen fuera de la huella; el shader comprueba también `v_piece_base`.

Evidencia: bloque V3-R12 reescrito (**134/0** en K1.4), K1.5 **44/0**,
`tools/verify.ps1` **ALL PASS**, 0 `SCRIPT ERROR` en 27 runners. Informe:
`reports/K1.5-D12-cutaway/REPORT.md`.

Matices pendientes para una futura D13: puertas/ventanas que puedan quedar
flotando sobre el zócalo cortado, altura exacta del corte
(`OCCLUSION_CUT_OFFSET = 12`) y acabado del borde del tejado.

---

## RESUMEN EJECUTIVO

**Proyecto:** CTA: New Origins — Sandbox criminal urbano isométrico 2:1 en Cáceres
**Estado:** K1.9 completado (última puerta visual). Sistema base sólido, testeado, sin deuda técnica grave.
**Próxima fase:** K2+ (simulación urbana, misiones, policía, economía) — requiere aprobación post-informe.

---

## TABLA DE MÓDULOS

| Módulo | Estado | Archivos principales | Lines | Tests | Dependencias |
|--------|--------|---------------------|-------|-------|--------------|
| **Core isométrico** | ✅ | `iso_math.gd`, `iso_config.gd`, `iso_tileset_factory.gd` | ~400 | K1.3a-ter 53/0 | — |
| **EdgeGrid + RoomGrid** | ✅ | `edge_grid.gd`, `room_grid.gd`, `edge_pathfinder.gd` | ~650 | K1.3b 25/0, K1.3c 66/0, K1.4 134/0 | Core |
| **Muros/aristas (render)** | ✅ | `wall_texture_factory.gd`, `wall_edge_renderer.gd`, `ground_texture_factory.gd` | ~600 | K1.3b 25/0 | EdgeGrid |
| **Colisión aristas** | ✅ | `edge_collision_layer.gd` | ~130 | K1.3c 66/0 | EdgeGrid |
| **FloorManager** | ✅ | `floor_manager.gd`, `floor_level.gd` | ~800 | K1.4 134/0 | RoomGrid, EdgeGrid |
| **Escaleras/transiciones** | ✅ | `stairs.gd` | ~350 | K1.4 134/0 | FloorManager |
| **Interiores/ChunkStreamer** | ✅ | `interior_zone.gd`, `interior_generator.gd`, `chunk_streamer.gd`, `legacy_wall_adapter.gd` | ~700 | K1.3e 14/0 | EdgeGrid, RoomGrid |
| **LightGrid + DayNight** | ✅ | `light_renderer.gd`, `light_grid.gd`, `day_night_cycle.gd` | ~550 | K1.5 | EdgeGrid |
| **PerceptionSystem** | ✅ | `perception_system.gd`, `vision_component.gd`, `field_of_view.gd` | ~550 | K1.5, K1.4 134/0 | LightGrid, EdgeGrid |
| **CharacterViewport (3D→2D)** | ✅ | `character_viewport.gd`, `character_viewport_pool.gd` | ~450 | K1.6 | — |
| **PostProcess** | ✅ | `post_process.gd`, `post_process.gdshader` | ~240 | K1.7 | — |
| **HUD + UI** | ✅ | `hud.gd`, `hud_theme.gd`, `moodle_panel.gd`, `health_panel.gd`, `context_menu.gd`, `action_progress.gd` | ~600 | K1.8, K1.9, K1.5 40/0 | PlayerController |
| **PlayerController** | ✅ | `player.gd` | ~560 | T0 17/0, K1.9 | Todos arriba |
| **NPCs + Vehículos** | ✅ | `npc.gd`, `police_npc.gd`, `vehicle.gd`, `ai_vehicle.gd`, `traffic_light.gd` | ~700 | K1.5 44/0, LOD 8-dir | CharacterViewportPool |
| **Inventario/Items/Crafting** | ✅ | `inventory.gd`, `item_stack.gd`, `item_data.gd`, `item_database.gd`, `recipe_data.gd`, `recipe_database.gd`, `crafting_system.gd`, `loot_table.gd` | ~1000 | Phase8-9 | — |
| **Needs/Health/Equipment/Skills** | ✅ | `needs.gd`, `body_health.gd`, `equipment_component.gd`, `skills_component.gd`, `*_component.gd` | ~800 | Phase8-9 | Inventory |
| **Mundo/Props** | ✅ | `world_item.gd`, `door.gd`, `window.gd`, `interactable.gd`, `street_lamp.gd`, `shop.gd`, `garden_plot.gd`, `fishing_spot.gd`, `foraging_spot.gd`, `heat_source.gd`, `furniture_prop.gd`, `restricted_zone.gd` | ~800 | — | EdgeGrid, Inventory |
| **Autoloads** | ✅ | `game_time.gd`, `game_state.gd`, `event_bus.gd`, `weather_manager.gd`, `event_manager.gd`, `crime_manager.gd`, `save_manager.gd`, `scene_manager.gd`, `startup_profiler.gd`, `visual_debug.gd`, `iso_config.gd`, `screenshot_helper.gd` | ~860 | — | — |
| **Tests** | ✅ | 27 suites en `src/tests/` | ~3768 | **ALL PASS** | Todos |

**Total código fuente:** ~129 archivos GDScript, ~14,000 líneas (sin tests), ~18,000 con tests.

---

## PLAN DE LIMPIEZA LEGACY K1.3d

**Objetivo:** Eliminar código legacy de muros/puertas/ventanas basado en TileMapLayer (`walls_layer`, `WallsN`/`WallsW` legacy) tras validación V3.

| Componente | Qué borrar | Condición | Estimación |
|------------|------------|-----------|------------|
| `FloorLevel.walls_layer` | TileMapLayer legacy + colisión | V3 aprobada + tests K1.4 134/0 | 1 sesión |
| `FloorLevel` legacy draw | `walls_layer.visible = not enabled` en `set_edge_walls_enabled` | V3 aprobada | 0.5 sesión |
| `DoorInteractable`/`WindowInteractable` legacy colliders | `_blocker_shape` (StaticBody2D) legacy | V3 aprobada + EdgeCollisionLayer cubre todo | 0.5 sesión |
| `test_world.gd` modo legacy | `KEY_7` toggle, `set_edge_walls_enabled`, `_wall_edge_renderers`, `_edge_collision_layers`, `_edge_pathfinders` arrays | V3 aprobada | 1 sesión |
| `test_world.tscn` | Nodos legacy si los hay | V3 aprobada | 0.5 sesión |
| `interactable.gd` | `set_floor_active` legacy path | V3 aprobada | 0.5 sesión |

**Total estimado:** 4-5 sesiones **tras aprobación explícita V3**. No borrar nada antes.

---

## PLACEHOLDER vs FINAL ART

| Asset | Estado actual | Qué necesita | Prioridad |
|-------|---------------|--------------|-----------|
| **Suelo (tiles 128×64)** | Procedural `ground_texture_factory.gd` (ruido, macro, variants) | Tileset artístico Cáceres: asfalto, acera, hierba, tierra, plaza | Alta |
| **Muros (128×256, aristas N/W)** | Procedural `wall_texture_factory.gd` (ladrillo, yeso, piedra, variants, doors/windows baked) | Texturas PBR/hand-painted: ladrillo visto, enlucido, piedra, esquinas, dinteles | Alta |
| **Tejados (128×64 + height 192)** | Procedural (teja curva, color variants) | Teja árabe, pizarra, chapa, aleros, caballetes | Alta |
| **Personaje (1.73 m)** | Modelo Blender `char_base.glb`: cabeza, torso, brazos y piernas separados,\npies en el suelo, teñido por instancia, accesorios cap/badge/bag/apron | Texturas/PBR finales, más variantes de ropa, LOD 8-dir por distancia | Alta |
| **NPCs (pool fallback 8-dir)** | Sprites pre-renderizados desde CharacterViewport | Mismos modelos que jugador + variants ropa/color | Alta |
| **Vehículos** | Cápsulas/boxes procedurales | Modelos low-poly: turismo, furgoneta, moto, patrulla | Media |
| **Props/Items (100+)** | Iconos procedurales `item_icon_factory.gd` (formas geométricas + color) | Atlas iconos 64×64 estilo UI + models 3D para world items | Media |
| **Muebles interiores** | Procedural `interior_generator.gd` (cajas, camas, mesas, sillas) | Kit modular Blender: residential, commercial, industrial | Media |
| **Farolas/Iluminación** | `street_lamp.gd` PointLight2D + `light_renderer.gd` BFS | Modelos farola, poste, cableado; light cookies para ventanas | Media |
| **Efectos (partículas, clima)** | Nulo | Lluvia, niebla, humo, charcos, wetness shader | Baja |

**Pipeline propuesto:** Blender → glTF 2.0 → Godot 4.7 (Forward+). Naming: `res://assets/art/{tiles,walls,roofs,characters,props,vehicles,effects}/`. Registro en `ASSETS_MANIFEST.csv` (autor, URL, licencia CC BY 4.0/CC0, fecha).

---

## PROPUESTA KIT ARTE BLENDER (Isométrico 2:1)

### Especificaciones técnicas
- **Proyección:** 2:1 (tile 128×64 px en pantalla = 1m×1m mundo)
- **Cámara Blender:** Ortográfica, ángulo 30° elevación, 45° azimut (o 35.264°/45° para true 2:1 dimétrico)
- **Altura de planta:** 192 px = 3m mundo (3 tiles apilados = 1 planta)
- **Tile base:** 128×64 px render → 128×64 px textura (1:1) o 256×128 para @2x
- **Muros:** Piezas 128×256 px (N face 128×192 + W face 128×192, overlap 64px)
- **Personaje:** 1.75m altura → ~112 px en pantalla. Render 8-dir × 3 estados (idle/walk/run) × equip variants
- **Formato:** glTF 2.0 (embebido o +textures), PBR metallic-roughness, albedo/normal/ORM/emission
- **Naming:** `{type}_{variant}_{dir}_{state}.glb` ej: `wall_brick_n_idle.glb`, `char_base_walk_e.glb`

### Entregables mínimos para MVP (K2)
1. **Tileset suelo** (8 variants mínimo): asfalto, acera, hierba, tierra, plaza, bordillo, cruce, manhole
2. **Muros** (4 materiales × N/W + corners): ladrillo, yeso, piedra, chapa
3. **Tejaos** (3): teja árabe, pizarra, chapa
4. **Personaje base** (rig + 8-dir idle/walk/run): body, head, hands, feet meshes separados para equip
5. **Props esenciales** (20): puerta, ventana, farola, banco, papelera, coche, contenedor, señal

### Estimación esfuerzo arte
- **Artista solo (Blender):** 80-120h para MVP kit
- **Si haces tú (programmer art):** 40-60h aprendiendo + ejecutando
- **Assets CC0/Kitbash adaptados:** 20-30h integración + retoques

---

## HOJA DE RUTA POST-INFORME (K2+)

| Fase | Objetivo | Sesiones | Dependencias |
|------|----------|----------|--------------|
| **K2.1** CrimeManager + Economy | Delitos, testigos, dinero, precios dinámicos | 5-8 | CrimeManager skeleton, Shop, Inventory |
| **K2.2** NPC Schedules + Factions | Rutinas diarias, grupos, reputación | 8-12 | NPC, Pathfinder, Needs, Time |
| **K2.3** Traffic + Vehicles | Rutas, semáforos, parking, fuel | 5-8 | Vehicle, AIVehicle, TrafficLight |
| **K2.4** Quest System | Encargos, diálogos, ramificación, recompensas | 8-12 | EventManager, Inventory, NPC |
| **K3** Police/Wanted | Niveles búsqueda, persecución, arresto, soborno | 8-12 | CrimeManager, PoliceNPC, Factions |
| **K4** Interiors Profundos | Generación procedural edificios, persistencia, loot | 10-15 | InteriorGenerator, ChunkStreamer, SaveManager |
| **K5** Save/Load Completo | Mundo, NPCs, vehicles, time, quests, player | 5-8 | SaveManager skeleton, all serializables |
| **K6** Main Flow | Character creation, new game/continue, settings, tutorial | 5-8 | SceneManager, GameState, UI |
| **K7** Arte Final | Reemplazo placeholders (ver tabla arriba) | 20-40 | Kit Blender entregado |
| **K8** Audio | SFX, música adaptativa, radio, footsteps, ambient | 5-10 | — |
| **K9** Optimización | LOD NPCs, chunk culling, light cache, 60 FPS | 5-10 | Profiler, VisualDebug |
| **K10** Polish/QA | Balance, bugs, accesibilidad, localización ES/EN | 8-15 | — |

**Total post-informe estimado:** 92-160 sesiones (6-12 meses a 2-3/semana)

---

## DECISIONES Y RIESGOS CLAVE

1. **No borrar legacy K1.3d** hasta aprobación explícita V3 (puerta visual). Interruptor `KEY_7` queda.
2. **Occlusion cutaway (K1.4-V3-R12) CASI CONSEGUIDO** — cutaway duro estilo
   Project Zomboid (D12): tejado y plantas superiores fuera, muros cortados a la
   altura de los pies, suelo y mobiliario conservados. Pendiente de matizar en
   una D13 (puertas/ventanas en el corte, altura del corte, borde del tejado).
3. **CharacterViewport pool** con LOD real: NPC lejos (>680 px) usan sprites
   8-dir pre-renderizados y devuelven el viewport; cerca (<560 px) vuelven al
   render 3D en vivo. `SPRITE_SCALE=0.85` (~102 px) con pies anclados.
4. **LightGrid usa textura planta 1 en shader** (bug conocido) — revisar en K2.1.
5. **SaveManager** es skeleton; serialización completa necesita K5.
6. **No hay deuda técnica grave** — arquitectura modular, tests ALL PASS, 0 warnings críticos.

---

## PRÓXIMA ACCIÓN REQUERIDA

**K1.5-D12 cerrado como «casi conseguido»** (2026-12-09) por decisión del
usuario. No se toca más hasta elegir la siguiente tarea.

Opciones, en orden recomendado:

1. **K1.5-D13 — Matizar el cutaway** (1-2 sesiones): ocultar o recortar
   puertas/ventanas dentro de la huella, afinar `OCCLUSION_CUT_OFFSET` y el borde
   del tejado, revisar el corte con el jugador pegado al muro. Cierra del todo
   la deuda visual abierta.
2. **K2.1 — CrimeManager + Economy** con el kit de arte Blender en paralelo:
   siguiente fase del roadmap (`reports/GLOBAL-2026-12-06.md`), pero requiere que
   el usuario elija scope MVP o completo.
3. **Diseño definitivo de personajes**, aplazado expresamente por el usuario.

La limpieza legacy K1.3d sigue condicionada a aprobación explícita de V3.