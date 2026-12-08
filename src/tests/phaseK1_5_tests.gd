extends Node
## Tests permanentes de las entregas K1.5-K1.9 (auditoría 2026-12-06).
## Cubren los defectos D1-D4, D7 y D8 sin depender de renderizado real.

var _passes: int = 0
var _failures: int = 0


func _ready() -> void:
	await _test_post_process_covers_viewport()
	await _test_hud_layout()
	await _test_action_progress_flow()
	await _test_npc_visual_node()
	await _test_world_npcs_move_and_character_scale()
	_test_light_renderer_active_floor()
	_test_player_sprite_frame()
	await _test_context_menu()
	_test_npc_lod_thresholds()

	print("[TESTS K1.5] %d passed, %d failed" % [_passes, _failures])
	get_tree().quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		_passes += 1
	else:
		_failures += 1
		printerr("[FAIL] " + message)


## D1: el quad del post-proceso debe cubrir el viewport, no medir 2x2 px.
func _test_post_process_covers_viewport() -> void:
	var pp: PostProcess = PostProcess.new()
	add_child(pp)
	await get_tree().process_frame
	var overlay: Polygon2D = pp.get("_overlay") as Polygon2D
	_check(overlay != null, "PostProcess crea PostProcessOverlay")
	if overlay != null:
		var min_p: Vector2 = Vector2(INF, INF)
		var max_p: Vector2 = Vector2(-INF, -INF)
		for p: Vector2 in overlay.polygon:
			min_p = min_p.min(p)
			max_p = max_p.max(p)
		var screen: Vector2 = get_viewport().get_visible_rect().size
		_check(min_p.is_equal_approx(Vector2.ZERO), "PostProcess empieza en (0,0)")
		_check((max_p - min_p).is_equal_approx(screen),
			"PostProcess cubre el viewport (%s vs %s)" % [max_p - min_p, screen])
	pp.queue_free()
	await get_tree().process_frame


## D3/D4: salud arriba-derecha, barra de acción centrada y con tamaño.
func _test_hud_layout() -> void:
	var hud: HUD = HUD.new()
	add_child(hud)
	await get_tree().process_frame
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var health: Control = hud.get_node("HealthPanel") as Control
	var moodle: Control = hud.get_node("MoodlePanel") as Control
	var action: Control = hud.get_node("ActionProgress") as Control

	_check(health.global_position.x > screen.x * 0.5,
		"HealthPanel está en la mitad derecha (x=%.0f)" % health.global_position.x)
	_check(health.global_position.x + health.size.x <= screen.x + 1.0,
		"HealthPanel no se sale por la derecha")
	_check(moodle.global_position.x < screen.x * 0.5,
		"MoodlePanel está en la mitad izquierda")
	_check(action.size.x >= 200.0 and action.size.y > 0.0,
		"ActionProgress tiene tamaño propio (%s)" % action.size)
	var center_x: float = action.global_position.x + action.size.x * 0.5
	_check(absf(center_x - screen.x * 0.5) < 2.0,
		"ActionProgress está centrada (centro=%.0f, pantalla=%.0f)" % [center_x, screen.x * 0.5])
	_check(not action.visible, "ActionProgress empieza oculta")

	# D5: el bloque de texto legacy solo aparece con debug activo.
	var legacy: Label = hud.get_node("LegacyDebugHUD") as Label
	_check(legacy.visible == false, "HUD legacy oculto sin debug")
	hud.queue_free()
	await get_tree().process_frame


## D4: la barra se muestra, progresa, completa y se oculta.
func _test_action_progress_flow() -> void:
	var action: ActionProgress = ActionProgress.new()
	action.position = Vector2.ZERO
	action.size = Vector2(260, 64)
	add_child(action)
	await get_tree().process_frame
	var state: Dictionary = {"done": false}
	action.start(0.12, "Prueba", func() -> void: state["done"] = true)
	_check(action.visible, "ActionProgress visible al empezar")
	await get_tree().create_timer(0.25).timeout
	_check(bool(state["done"]), "ActionProgress llama a on_complete")
	_check(not action.visible, "ActionProgress se oculta al terminar")
	action.queue_free()
	await get_tree().process_frame


## D7: los NPC deben tener un nodo visual (sprite) aunque el pool no exista
## en headless. El render 3D se comprueba en la escena principal.
func _test_npc_visual_node() -> void:
	var npc: NPC = NPC.new()
	npc.waypoints = []
	add_child(npc)
	await get_tree().process_frame
	_check(npc.get_node_or_null("CharacterSprite") != null, "NPC tiene CharacterSprite")
	var sprite: Sprite2D = npc.get_node("CharacterSprite") as Sprite2D
	_check(sprite.scale.is_equal_approx(Vector2.ONE * CharacterViewport.SPRITE_SCALE),
		"NPC dibuja el sprite a escala de mundo (%.2f)" % sprite.scale.x)
	_check(sprite.offset.is_equal_approx(CharacterViewport.FEET_SPRITE_OFFSET),
		"NPC ancla el sprite en los pies")
	var dir: int = npc.get_visual_direction()
	_check(dir >= 0 and dir <= 7, "NPC expone dirección visual 0-7")
	npc.queue_free()
	await get_tree().process_frame


## Regresión: los NPCs en TestWorld deben patrullar al aire libre sin atascarse
## y CharacterViewport debe usar escala humanoide (no cilindro gigante recortado).
func _test_world_npcs_move_and_character_scale() -> void:
	var vp_script: Script = preload("res://scripts/render/character_viewport.gd")
	var vp: CharacterViewport = vp_script.new() as CharacterViewport
	_check(vp.ortho_size >= 3.0, "CharacterViewport ortho_size >= 3.0 para encuadre completo (%.2f)" % vp.ortho_size)
	_check(vp.has_method("set_appearance"), "CharacterViewport soporta apariencia diferenciada")
	vp.free()

	var tw_scene: PackedScene = load("res://scenes/world/test_world.tscn") as PackedScene
	var tw: Node = tw_scene.instantiate()
	add_child(tw)
	for _frame in range(600):
		if tw.has_method("get_player") and tw.get_player() != null:
			break
		await get_tree().process_frame

	var npcs: Array = get_tree().get_nodes_in_group(&"npc")
	_check(npcs.size() >= 3, "TestWorld tiene al menos 3 NPCs activos (%d)" % npcs.size())
	var initial_positions: Dictionary = {}
	for n: Node in npcs:
		var npc: NPC = n as NPC
		_check(not npc.waypoints.is_empty(), "%s tiene waypoints de patrulla" % npc.npc_name)
		initial_positions[npc.get_instance_id()] = npc.global_position

	for _step in range(90):
		await get_tree().physics_frame

	for n: Node in npcs:
		var npc: NPC = n as NPC
		var start_pos: Vector2 = initial_positions[npc.get_instance_id()]
		var moved: float = npc.global_position.distance_to(start_pos)
		_check(moved > 20.0, "%s se desplaza por su ruta exterior (%.1f px)" % [npc.npc_name, moved])

	tw.queue_free()
	await get_tree().process_frame


## D2: el overlay debe muestrear la planta activa, no la última creada.
func _test_light_renderer_active_floor() -> void:
	var lr: LightRenderer = LightRenderer.new()
	var grids: Dictionary = {
		0: LightGrid.new(2, 2),
		1: LightGrid.new(2, 2),
	}
	lr.set("_light_grids", grids)
	GameState.current_floor = 0
	_check(int(lr.call("_resolve_active_floor")) == 0, "Luz usa la planta 0 si el jugador está en 0")
	GameState.current_floor = 1
	_check(int(lr.call("_resolve_active_floor")) == 1, "Luz usa la planta 1 si el jugador está en 1")
	GameState.current_floor = 9
	_check(int(lr.call("_resolve_active_floor")) == 0, "Luz cae a la primera planta si la activa no existe")
	GameState.current_floor = 0
	lr.free()


## D8: el sprite del jugador no debe arrancar en un frame inexistente.
func _test_player_sprite_frame() -> void:
	var scene: PackedScene = load("res://scenes/entities/player.tscn") as PackedScene
	var player: Node = scene.instantiate()
	var sprite: Sprite2D = player.get_node("CharacterSprite") as Sprite2D
	_check(sprite.frame == 0, "CharacterSprite del jugador empieza en frame 0")
	_check(sprite.hframes * sprite.vframes == 1, "Sprite del jugador es de un solo frame")
	player.free()


class DummyInteractable extends Interactable:
	var calls: Array[String] = []

	func get_prompt_text() -> String:
		return "[E] Usar  |  [C] Alternativa"

	func get_context_actions() -> Array[String]:
		return ["Usar", "Alternativa"]

	func interact(_actor: Node2D) -> void:
		calls.append("interact")

	func interact_alt(_actor: Node2D) -> void:
		calls.append("alt")


class MockHud extends Node:
	var shown: bool = false
	var last_target: Node = null
	var last_actions: Array = []

	func show_context_menu(_pos: Vector2, target: Node, actions: Array[String]) -> void:
		shown = true
		last_target = target
		last_actions = actions


## D6: el clic derecho debe abrir un menú contextual con las acciones del
## interactable/NPC bajo el cursor, y elegir una acción debe ejecutarla.
func _test_context_menu() -> void:
	var dummy: DummyInteractable = DummyInteractable.new()
	add_child(dummy)
	var acts: Array[String] = dummy.get_context_actions()
	_check(acts == ["Usar", "Alternativa"], "Interactable expone sus acciones contextuales")

	dummy.perform_context_action(null, "Alternativa")
	_check(dummy.calls == ["alt"], "perform_context_action ejecuta la acción alternativa")
	dummy.perform_context_action(null, "Usar")
	_check(dummy.calls == ["alt", "interact"], "perform_context_action ejecuta la acción principal")

	var hud: HUD = HUD.new()
	add_child(hud)
	hud._on_context_action_selected("Alternativa", dummy)
	_check(dummy.calls.size() == 3 and dummy.calls[2] == "alt",
		"HUD ejecuta la acción contextual elegida")
	hud.queue_free()
	dummy.queue_free()

	# El jugador elige el objetivo bajo el cursor y avisa al HUD.
	var scene: PackedScene = load("res://scenes/entities/player.tscn") as PackedScene
	var player: PlayerController = scene.instantiate() as PlayerController
	add_child(player)
	await get_tree().process_frame
	var mock: MockHud = MockHud.new()
	add_child(mock)
	player.set_hud(mock)
	var target: DummyInteractable = DummyInteractable.new()
	add_child(target)
	target.global_position = Vector2(500, 500)
	player.global_position = Vector2(460, 500)
	player.set("_nearby_interactables", [target] as Array[Interactable])
	var opened: bool = player.call("_open_context_menu", Vector2(504, 498))
	_check(opened, "clic derecho sobre un interactable abre el menú")
	_check(mock.shown and mock.last_target == target,
		"el menú apunta al interactable bajo el cursor")
	_check(mock.last_actions == ["Usar", "Alternativa"],
		"el menú incluye todas las acciones del objetivo")

	mock.shown = false
	var empty_opened: bool = player.call("_open_context_menu", Vector2(2400, 2400))
	_check(not empty_opened and not mock.shown,
		"clic derecho sobre el vacío no abre el menú")

	# Fuera del alcance de interacción tampoco se abre, aunque el clic caiga
	# sobre la forma del objeto.
	player.set("_nearby_interactables", [] as Array[Interactable])
	player.global_position = Vector2.ZERO
	mock.shown = false
	var remote_opened: bool = player.call("_open_context_menu", Vector2(504, 498))
	_check(not remote_opened and not mock.shown,
		"un interactable fuera de alcance no abre el menú")

	player.queue_free()
	mock.queue_free()
	target.queue_free()


## LOD 8-dir: los umbrales deben tener histéresis para no parpadear.
func _test_npc_lod_thresholds() -> void:
	var npc: NPC = NPC.new()
	add_child(npc)
	var near: float = npc.lod_live_distance - 40.0
	var far: float = npc.lod_fallback_distance + 40.0
	var band: float = (npc.lod_live_distance + npc.lod_fallback_distance) * 0.5
	_check(not npc.should_use_fallback(near, false), "NPC cerca usa el viewport 3D")
	_check(npc.should_use_fallback(far, false), "NPC lejos usa el fallback 8-dir")
	_check(npc.should_use_fallback(band, true), "dentro de la histéresis se mantiene el fallback")
	_check(not npc.should_use_fallback(near - 20.0, true), "al acercarse vuelve al viewport 3D")
	npc.queue_free()
