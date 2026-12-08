# K1.5-D8 — Personajes con modelo Blender y escaleras desbloqueadas

Fecha: 2026-12-08
HEAD previo auditado: `12ed5dd` (K1.5-D7b escala y patrulla visible de NPC)
Alcance: sustituir el modelo procedural de cápsulas por un modelo Blender original (cabeza, torso, brazos y piernas separados) y corregir el bloqueo del personaje al cambiar de planta en las escaleras. No se toca el legacy K1.3d ni se reabre R12.

## Diagnóstico

- El personaje se renderizaba desde un modelo procedural de cáspulas simple (torso, cabeza-esfera, brazos/piernas-cápsula): se veía como un "cilindro" y las piernas resultaban desproporcionadas. Todos los NPC usaban el mismo modelo sin variante visible.
- Al cambiar de planta en las escaleras, el jugador se reparenta; `_exit_tree()` liberaba su `CharacterViewport` al pool. Como `_ready()` no se vuelve a ejecutar al reentrar al árbol, el sprite se quedaba con la última textura y la animación congelada (la física seguía moviéndose).

## Cambios

### Modelo Blender como base del personaje

`src/assets/characters/char_base.glb` (generado con Blender 5.2.3 LTS, `tools/blender/build_character.py`)
- Jerarquía: `char_base` (Node3D raíz) con `Torso`, `Chest`, `Hips`, `HeadPivot` (Head/Hair/Nose/Cap/CapBrim/FaceBand), `LeftArmPivot`/`RightArmPivot` (Arm+Hand), `LeftLegPivot`/`RightLegPivot` (Leg+Shoe) y accesorios bajo Torso (`Bag`, `BagStrap`, `Badge`, `Apron`).
- Pies en y=0, altura ~1.73 m, proporciones humanas. No contiene animación (las animaciones idle/walk/run son del `AnimationPlayer` procedural con pistas relativas a los pivotes, biblioteca `""`).

`src/scripts/render/character_viewport.gd`
- `_setup_3d_scene()` instancia `model_path` (`char_base.glb`) como `_character_root` en lugar de construir cápsulas procedurales. Si la carga falla, se genera un modelo procedural de respaldo (`use_procedural_fallback`).
- `_capture_materials_and_accessories()` recorre el modelo, duplica cada material por instancia (`base_mat.duplicate()` como `material_override`) y agrupa copias por intención ("Shirt", "Pants", "Hair", "Skin", "Shoes", "Accent"); así teñir un personaje no afecta a los demás. Captura también los nodos accesorio por nombre (Cap, CapBrim, Bag, BagStrap, Badge, Apron).
- `set_appearance()` aplica el color a todas las copias de cada intención (`_aplicar_a_intencion`).
- `set_accessory(name, show)` activa/desactiva un accesorio por nombre (sirve para diferenciar variantes sin duplicar modelos).

`src/scripts/entities/npc.gd`
- Nuevos exports: `wear_cap`, `wear_badge`, `wear_bag`, `wear_apron`.
- `_setup_visual()` llama a `set_accessory` para cada uno tras `set_appearance`.

`src/scripts/world/test_world.gd`
- María: `wear_bag = true`.
- Policía: `wear_cap = true`, `wear_badge = true`, uniforme oscuro (shirt #273549, pants #1c2430).
- Carlos: civil sin accesorios.

### Escaleras sin bloqueo

`src/scripts/entities/player.gd`
- Nuevo `_enter_tree()`: al cambiar de planta el jugador reentra al árbol y `_ready()` no se repite, así que se vuelve a pedir un `CharacterViewport` al pool con `call_deferred("_ensure_viewport")`. Ya no se queda con la textura/animación congelada.

## Pruebas

- `src/tests/visual/_model_probe.tscn`: verifica jerarquía del GLB (13 nodos mesh, materiales Shirt/Pants/Hair/Skin/Shoes/Accent), AABB pies en y=0, altura 1.73 m.
- `src/tests/visual/_npc_variants_probe.tscn`: 3 NPCs, 3 colores de camisa distintos, accesorios por variante, jugador con modelo GLB cargado (6 materiales, 6 accesorios).
- `src/tests/visual/_stairs_probe.tscn`: subida caminando `anim=walk`, transición a planta 1 en f=75, `locked=false` durante y después, desplazamiento tras soltar = 109,6 px.
- `src/tests/visual/_npc_probe.tscn`: movimiento de los 3 NPC con el nuevo modelo (María +222 px, Carlos +187 px, policía +563 px en 9 s, waypoints 1→2→3).
- `src/tests/phaseK1_5_tests.gd`: 31 comprobaciones (incluye escala 0.85 y anclaje de pies).
- `tools/verify.ps1`: VERIFY: ALL PASS.
- `res://scenes/main/main.tscn` headless: exit 0, sin errores de script; captura `capture_v3.png` err=0.

## Revisión adversaria

- Los materiales del GLB son recursos compartidos entre instancias: sin el `duplicate()` por instancia, `set_appearance` del jugador teñiría a todos los NPC. Verificado con `_materials` de 6 claves por viewport.
- La dirección visual del modelo depende del giro del CharacterRoot (`set_direction` rota y); la cámara isométrica (30°/45°, ortho_size=3.3) mantiene ~78 px/m coherente con `IsoConfig.PPM_V`.
- Las rutas de los NPC siguen fuera de edificios (acera/plaza); ninguna pasa por muros.
- Las escaleras siguen sin [E] y sin teletransporte; cutaway solo en interiores.

## Segundo pase (D8b): accesorios que parecían cajas

### Diagnóstico

- El GLB exportaba todos los accesorios visibles. `set_accessory` solo activaba los que la variante pedía, pero **nunca ocultaba** los demás; por eso el jugador, María, Carlos y el policía mostraban gorra, visera, delantal, placa, bolso y correa a la vez, como cajas rosadas pegadas a la cabeza y al torso.
- Además, la gorra era una caja plana y la banda frontal sobresalía de la cara.

### Cambios

`src/scripts/render/character_viewport.gd`
- `_capture_materials_and_accessories` oculta todos los accesorios al capturarlos (`mi.visible = false`).
- `set_accessory("Cap", true)` activa también `CapBrim`; `set_accessory("Bag", true)` activa también `BagStrap`.

`tools/blender/build_character.py`
- Gorra rediseñada como cúpula achatada + visera inclinada, con material `CapCloth` azul oscuro.
- Placa fina con material metálico `Metal`; bolso y correa de cuero (`Leather`); delantal `ApronCloth` (oculto por defecto).
- Eliminada `FaceBand`; añadidos ojos oscuros integrados (`EyeLeft`/`EyeRight`) y nariz más pequeña. Pelo ligeramente más bajo y achatado.

### Evidencia

- `_npc_variants_probe.tscn`: María visibles `["BagStrap","Bag"]`; Carlos `[]`; policía `["Badge","CapBrim","Cap"]`; jugador `[]`; 10 materiales por instancia.
- `_model_probe.tscn`: sin `FaceBand`; nuevos materiales `CapCloth`, `Metal`, `Leather`, `ApronCloth`, `Eyes`; AABB pies en y=0, altura 1,72 m.
- Capturas: `k15b_blender_fixed.png` (general) y `k15b_lineup.png` (primer plano de los cuatro).
- `phaseK1_5_test_runner`: 31/0; `tools/verify.ps1`: ALL PASS.

## Pendiente

- **D6** (menú contextual) sigue abierto.
- **LOD/fallback 8-dir**: pre-renderizado disponible pero no activado por distancia.
- Input físico real de teclado/ratón no probado en esta ejecución: **no verificado**.
- Informe global anterior: `reports/GLOBAL-2026-12-06.md`.
