extends Node2D
## Sonda de integración de D6: carga la escena principal, coloca al jugador
## junto a una ventana y simula un clic derecho real (evento de ratón) para
## comprobar que el menú contextual se abre con las acciones del objeto y que
## elegir una acción la ejecuta.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/main.tscn")


func _ready() -> void:
	var main: Node2D = MAIN_SCENE.instantiate() as Node2D
	add_child(main)
	var world: Node = main.get_node_or_null("TestWorld")
	if world == null:
		push_error("[ContextMenuProbe] no se encontró TestWorld")
		get_tree().quit(1)
		return
	for _i in range(900):
		if world.has_method("get_player") and world.get_player() != null:
			break
		await get_tree().process_frame
	var player: PlayerController = world.get_player() as PlayerController
	var hud: HUD = player.get("_hud") as HUD
	if player == null or hud == null:
		push_error("[ContextMenuProbe] jugador o HUD no disponible")
		get_tree().quit(1)
		return

	var window: WindowInteractable = _find_floor_zero_window(world)
	if window == null:
		push_error("[ContextMenuProbe] no se encontró ventana en planta 0")
		get_tree().quit(1)
		return

	# Junto a la ventana, quieto, con la cámara centrada y sin suavizado.
	player.set_physics_process(false)
	player.velocity = Vector2.ZERO
	player.global_position = window.global_position + Vector2(0.0, 40.0)
	var camera: Camera2D = get_viewport().get_camera_2d()
	if camera != null:
		camera.position_smoothing_enabled = false
		camera.set("look_ahead_strength", 0.0)
		camera.offset = Vector2.ZERO
		camera.global_position = player.global_position
	for _i in range(6):
		await get_tree().process_frame

	# Clic derecho sintético sobre la ventana: pasa por el mismo camino que el
	# ratón real (evento -> canvas transform -> _open_context_menu).
	var screen_pos: Vector2 = get_viewport().get_canvas_transform() * window.global_position
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	click.position = screen_pos
	player._unhandled_input(click)
	for _i in range(4):
		await get_tree().process_frame

	var menu: GameContextMenu = hud.get("_context_menu") as GameContextMenu
	var visible_now: bool = menu != null and menu.visible
	var item_count: int = menu.get_item_count() if menu != null else -1
	var texts: Array[String] = []
	if menu != null:
		for i: int in range(menu.get_item_count()):
			texts.append(menu.get_item_text(i))
	print("[ContextMenuProbe] window=%s player_dist=%.1f menu_visible=%s items=%d texts=%s" % [
		window.name, player.global_position.distance_to(window.global_position),
		str(visible_now), item_count, str(texts),
	])
	print("[ContextMenuProbe] wasted_click=%s" % str(screen_pos))

	var img: Image = get_viewport().get_texture().get_image()
	var path: String = "user://context_menu_probe.png"
	print("[ContextMenuProbe] save=", path, " err=", img.save_png(path))

	# Elige "cortinas" (segunda acción) y comprueba que el estado cambia.
	var before: bool = window.curtains_closed
	if menu != null and item_count > 1:
		menu.hide()
		menu._on_index_pressed(1)
		await get_tree().create_timer(0.9).timeout
	print("[ContextMenuProbe] curtains before=%s after=%s" % [
		str(before), str(window.curtains_closed)
	])

	# Segundo caso: NPC. Se coloca al jugador junto a un viandante y se hace
	# clic derecho sobre su torso.
	var npcs: Array = get_tree().get_nodes_in_group(&"npc")
	if not npcs.is_empty() and menu != null:
		var npc: NPC = npcs[0] as NPC
		player.global_position = npc.global_position + Vector2(0.0, 40.0)
		if camera != null:
			camera.global_position = player.global_position
		for _i in range(6):
			await get_tree().process_frame
		var npc_screen: Vector2 = get_viewport().get_canvas_transform() * (npc.global_position + Vector2(0.0, -60.0))
		var click_npc: InputEventMouseButton = InputEventMouseButton.new()
		click_npc.button_index = MOUSE_BUTTON_RIGHT
		click_npc.pressed = true
		click_npc.position = npc_screen
		player._unhandled_input(click_npc)
		for _i in range(4):
			await get_tree().process_frame
		var npc_texts: Array[String] = []
		for i: int in range(menu.get_item_count()):
			npc_texts.append(menu.get_item_text(i))
		print("[ContextMenuProbe] npc=%s menu_visible=%s texts=%s" % [
			npc.npc_name, str(menu.visible), str(npc_texts)
		])
		menu.hide()
	get_tree().quit()


func _find_floor_zero_window(world: Node) -> WindowInteractable:
	var floor_zero: Node = world.get("_floor_0") as Node
	if floor_zero != null:
		var found: WindowInteractable = _find_window_recursive(floor_zero)
		if found != null:
			return found
	return _find_window_recursive(world)


func _find_window_recursive(node: Node) -> WindowInteractable:
	if node is WindowInteractable:
		return node as WindowInteractable
	for child: Node in node.get_children():
		var found: WindowInteractable = _find_window_recursive(child)
		if found != null:
			return found
	return null
