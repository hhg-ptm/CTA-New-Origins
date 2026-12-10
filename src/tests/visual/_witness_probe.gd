extends Node2D
## Sonda visual K2.1b: robar en la tienda con un testigo cerca debe subir la
## búsqueda y mostrarla en el HUD; sin testigos el robo queda impune.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/main.tscn")

var _world: Node
var _player: PlayerController
var _floor_zero: FloorLevel
var _shop_ui: ShopUI
var _hud: HUD
var _shop: Shop
var _witness: NPC


func _ready() -> void:
	var main: Node2D = MAIN_SCENE.instantiate() as Node2D
	add_child(main)
	_world = main.get_node_or_null("TestWorld")
	if _world == null:
		push_error("[WitnessProbe] no se encontró TestWorld")
		get_tree().quit(1)
		return
	for _i in range(900):
		if _world.has_method("get_player") and _world.get_player() != null:
			break
		await get_tree().process_frame
	_player = _world.get_player() as PlayerController
	_floor_zero = _world.get("_floor_0") as FloorLevel
	_shop_ui = main.get_node_or_null("ShopUI") as ShopUI
	_hud = _world.get_node_or_null("HUD") as HUD
	if _player == null or _floor_zero == null or _shop_ui == null or _hud == null:
		push_error("[WitnessProbe] falta jugador, planta, tienda o HUD")
		get_tree().quit(1)
		return
	_shop = _find_shop()
	for node: Node in get_tree().get_nodes_in_group(&"npc"):
		if node is NPC and (node as NPC).npc_name == "María":
			_witness = node as NPC
			break
	if _shop == null or _witness == null:
		push_error("[WitnessProbe] falta la tienda o el NPC testigo")
		get_tree().quit(1)
		return

	_player.set_physics_process(false)
	_witness.set_physics_process(false)
	_player.global_position = _cell(Vector2i(-9, -2))
	_witness.global_position = _cell(Vector2i(-8, -2))
	_reset_view()
	GameState.money = 20.0
	_reset_wanted()
	await get_tree().create_timer(0.5).timeout

	print("[WitnessProbe] testigos cerca=%d" % _witnesses_near_player())
	_steal_first()
	await get_tree().create_timer(0.4).timeout
	print("[WitnessProbe] con testigo: wanted=%d HUD='%s' visible=%s" % [
		CrimeManager.get_wanted_level(),
		_hud.get_node("StatusPanel/WantedLabel").text,
		str(_hud.get_node("StatusPanel/WantedLabel").visible),
	])
	_shot("witness_reported")

	# Sin testigos: el mismo robo no debe subir la búsqueda.
	_witness.global_position = _cell(Vector2i(5, 5))
	_reset_wanted()
	await get_tree().create_timer(0.2).timeout
	print("[WitnessProbe] testigos lejos=%d" % _witnesses_near_player())
	_steal_first()
	await get_tree().create_timer(0.4).timeout
	print("[WitnessProbe] sin testigo: wanted=%d HUD='%s' visible=%s" % [
		CrimeManager.get_wanted_level(),
		_hud.get_node("StatusPanel/WantedLabel").text,
		str(_hud.get_node("StatusPanel/WantedLabel").visible),
	])
	_shot("witness_unseen")
	get_tree().quit()


func _find_shop() -> Shop:
	for child: Node in _floor_zero.y_sort_root.get_children():
		if child is Shop:
			return child as Shop
	return null


func _cell(cell: Vector2i) -> Vector2:
	return _floor_zero.ground_layer.to_global(
		_floor_zero.ground_layer.map_to_local(cell)
	)


func _reset_wanted() -> void:
	CrimeManager.wanted_level = 0
	CrimeManager.wanted_changed.emit(0)


func _reset_view() -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam != null:
		cam.reset_smoothing()


func _witnesses_near_player() -> int:
	return CrimeManager.find_witnesses(
		_player.global_position, 0, _player.get_instance_id()
	).size()


func _steal_first() -> void:
	_shop_ui.open(_shop, _player)
	_shop_ui._selected_stock_index = 0
	_shop_ui._on_steal_pressed()
	_shop_ui.close()


func _shot(name: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png("user://%s.png" % name)
