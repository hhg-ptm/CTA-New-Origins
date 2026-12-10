# Estado del overhaul visual

## Tarea actual

**K1.5-D17 — El interior ya no se ve desde fuera** — implementado el 2026-12-10,
pendiente de validación visual del usuario. D15 se había construido sobre una
mala lectura de un mensaje anterior: se añadió la apertura por **proximidad**
para «leer» el interior, que es justo lo que el usuario no quiere. D17 la
retira: `InteriorZone.is_revealable()` y `NEAR_REVEAL_CELLS` desaparecen y
`FloorManager` solo abre el edificio cuando `is_occluding_player()` (jugador
detrás). `get_reveal_footprint()` devuelve solo la huella del edificio ocupado,
así que desde la calle no se revela ni una celda interior. Cuando solo tapa la
planta alta, `FloorLevel.set_roof_cap()` baja su tejado al techo de la planta
baja (sin máscara): la casa queda cerrada con su tejado de tejas y el jugador se
ve detrás. La losa de la planta alta no sirve (deja ver el hueco de la
escalera).

Evidencia D17: V3-R12 reescrito (**162/0** en K1.4), K1.5 **44/0**, K2.1
**53/0**; mutaciones `roof_cap=false` y «revelar la huella del oclusor» →
**1 fail** cada una. Sonda: delante/este/bar desde la calle `slice=false`,
tejado puesto, `vis=0.00`; a 5 celdas detrás `from=1`, planta baja intacta,
tejado bajado, `vis=0.00`; pegado a la casa `from=0` corte (límite conocido).
FPS 59,9/58,8. Informe: `reports/K1.5-D17-interior-oculto/REPORT.md`.

**K1.5-D16 — Solo desaparece la parte de arriba** — implementado el 2026-12-10
(antecedente). `FloorLevel.wall_covers_player()` mide, pieza a pieza y con el
Y-sort real, qué muros se dibujan por delante del jugador y se cruzan con su
sprite (110 px); `FloorManager._lowest_covering_floor()` empieza el corte en la
primera planta que lo tapa de verdad. Medido: a 1 celda detrás la planta baja sí
lo oculta; a 5 celdas detrás solo la planta alta. Se conserva en D17.

**K2.1 — Crimen, testigos y economía** — en curso (2026-12-10). Cuatro
subtareas: **K2.1a** dinero centralizado + HUD (implementada), **K2.1b** testigos
y denuncia (implementada), **K2.1c** precios dinámicos, **K2.1d** integración
visible. K2.1a: `GameState` es la única fuente de dinero (`money_changed`,
`can_afford/spend/earn`); tienda, multa y arresto pasan por ahí. K2.1b:
`CrimeManager.commit_crime()` solo sube la búsqueda con un NPC del grupo `npc`
en la misma planta, a ≤320 px y con línea de visión real contra `EdgeGrid`.

Evidencia K2.1a+b: `phaseK2_1_test_runner` **53/0**, phase11 9/0, phase12 11/0,
K1.5 44/0. Mutaciones: `spend()` sin control de saldo **30/3**; denunciar siempre
**40/13**. Informe: `reports/K2.1-crimen-economia/REPORT.md`.

No verificado (común): sondas con teletransporte, no caminando; sensación de lag
en tiempo real; testigos sin cono de orientación del NPC; casas del chunk OSM
aún sin interiores (K4). El cutaway **K1.5-D14 quedó cerrado y aprobado** (5/5
sí); D15 añade la lectura del interior desde la calle.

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
| **EdgeGrid + RoomGrid** | ✅ | `edge_grid.gd`, `room_grid.gd`, `edge_pathfinder.gd` | ~650 | K1.3b 25/0, K1.3c 66/0, K1.4 141/0 | Core |
| **Muros/aristas (render)** | ✅ | `wall_texture_factory.gd`, `wall_edge_renderer.gd`, `ground_texture_factory.gd` | ~600 | K1.3b 25/0 | EdgeGrid |
| **Colisión aristas** | ✅ | `edge_collision_layer.gd` | ~130 | K1.3c 66/0 | EdgeGrid |
| **FloorManager** | ✅ | `floor_manager.gd`, `floor_level.gd` | ~800 | K1.4 141/0 | RoomGrid, EdgeGrid |
| **Escaleras/transiciones** | ✅ | `stairs.gd` | ~350 | K1.4 141/0 | FloorManager |
| **Interiores/ChunkStreamer** | ✅ | `interior_zone.gd`, `interior_generator.gd`, `chunk_streamer.gd`, `legacy_wall_adapter.gd` | ~700 | K1.3e 14/0 | EdgeGrid, RoomGrid |
| **LightGrid + DayNight** | ✅ | `light_renderer.gd`, `light_grid.gd`, `day_night_cycle.gd` | ~550 | K1.5 | EdgeGrid |
| **PerceptionSystem** | ✅ | `perception_system.gd`, `vision_component.gd`, `field_of_view.gd` | ~550 | K1.5, K1.4 141/0 | LightGrid, EdgeGrid |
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
| `FloorLevel.walls_layer` | TileMapLayer legacy + colisión | V3 aprobada + tests K1.4 141/0 | 1 sesión |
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
2. **Occlusion cutaway (K1.4-V3-R13) APROBADO** — D13 corta con un plano
   horizontal real (25 % inferior) y D14 corrige los sprites: puertas/ventanas
   acompañan el fundido interior y la ventana se oculta en el corte exterior.
   D15 añade apertura por proximidad desde cualquier cara (2,5 celdas) y hace
   que la percepción considere visible el interior revelado, para poder leerlo
   antes de entrar. D12 queda como antecedente.
3. **CharacterViewport pool** con LOD real: NPC lejos (>680 px) usan sprites
   8-dir pre-renderizados y devuelven el viewport; cerca (<560 px) vuelven al
   render 3D en vivo. `SPRITE_SCALE=0.85` (~102 px) con pies anclados.
4. **LightGrid usa textura planta 1 en shader** (bug conocido) — revisar en K2.1.
5. **SaveManager** es skeleton; serialización completa necesita K5.
6. **No hay deuda técnica grave** — arquitectura modular, tests ALL PASS, 0 warnings críticos.

---

## PRÓXIMA ACCIÓN REQUERIDA

**Validación visual K1.5-D15** (ver `reports/LATEST.md`): responder 5 preguntas
sí/no sobre ver el interior de casa y bar desde fuera antes de entrar, el cierre
al alejarse y la independencia del cono de visión. Después sigue **K2.1c —
Precios dinámicos** (el precio sube al agotarse el stock y baja al reponerse,
visible en la tienda) y K2.1d integración. Si D15 pide más matices, se abre D16
sin tocar nada más.

La limpieza legacy K1.3d sigue condicionada a aprobación explícita de V3.