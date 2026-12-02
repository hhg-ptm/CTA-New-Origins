extends Node
## K1.4 edge-room classification, roof fading, floor hiding, and wall cutaway integration.

const WORLD_SCENE: PackedScene = preload("res://scenes/world/test_world.tscn")

var _passes: int = 0
var _failures: int = 0


func _ready() -> void:
	_test_edge_room_flood_fill()
	await _test_world_integration()
	print("[TESTS K1.4] %d passed, %d failed" % [_passes, _failures])
	get_tree().quit(0 if _failures == 0 else 1)


func _test_edge_room_flood_fill() -> void:
	var grid := EdgeGrid.new()
	for x in range(2, 5):
		grid.add_edge(x, 2, 0, EdgeGrid.WALL_N)
		grid.add_edge(x, 5, 0, EdgeGrid.WALL_N)
	for y in range(2, 5):
		grid.add_edge(2, y, 0, EdgeGrid.WALL_W)
		grid.add_edge(5, y, 0, EdgeGrid.WALL_W)
	grid.remove_edge(3, 5, 0, EdgeGrid.WALL_N)
	grid.add_edge(3, 5, 0, EdgeGrid.DOOR_N)
	var structural_changes: Array[int] = [0]
	grid.edge_structure_changed.connect(func(_cell: Vector2i, _floor: int): structural_changes[0] += 1)
	var rooms := RoomGrid.new()
	var bounds := Rect2i(0, 0, 8, 8)
	rooms.compute_from_edge_grid(grid, bounds, 0)
	_check(rooms.is_interior_world_cell(Vector2i(3, 3)), "EdgeGrid cerrado clasifica la celda central como interior")
	_check(not rooms.is_interior_world_cell(Vector2i(3, 1)), "El exterior conectado al borde conserva room_id exterior")
	grid.set_edge(3, 5, 0, EdgeGrid.DOOR_OPEN_N, true)
	_check(structural_changes[0] == 0, "Abrir la puerta no solicita reconstruir RoomGrid")
	rooms.compute_from_edge_grid(grid, bounds, 0)
	_check(rooms.is_interior_world_cell(Vector2i(3, 3)), "Una puerta abierta mantiene la clasificación estructural de habitación")
	grid.remove_edge(3, 5, 0, EdgeGrid.DOOR_N)
	rooms.compute_from_edge_grid(grid, bounds, 0)
	_check(not rooms.is_interior_world_cell(Vector2i(3, 3)), "Mutación: quitar la arista de puerta conecta la habitación con el exterior")


func _test_world_integration() -> void:
	var world := WORLD_SCENE.instantiate() as Node2D
	add_child(world)
	var floor_zero: FloorLevel
	var floor_one: FloorLevel
	for _frame in range(900):
		floor_zero = world.get("_floor_0") as FloorLevel
		floor_one = world.get("_floor_1") as FloorLevel
		if floor_zero != null and floor_one != null and floor_zero.room_grid != null and floor_one.room_grid != null:
			break
		await get_tree().process_frame
	_check(floor_zero != null and floor_one != null and floor_zero.room_grid != null, "TestWorld conecta RoomGrid a las dos plantas")
	if floor_zero == null or floor_one == null or floor_zero.room_grid == null:
		world.queue_free()
		return
	var house_inside := Vector2i(3, -3)
	_check(floor_zero.room_grid.is_interior_world_cell(house_inside), "RoomGrid reconoce el interior de la casa real")
	_check(not floor_zero.room_grid.is_interior_world_cell(Vector2i(0, 0)), "RoomGrid reconoce el exterior de la plaza")

	var player: PlayerController = world.get_player()
	var roof: TileMapLayer = floor_one.roof_layer
	player.current_floor = 0
	var ground_zone: InteriorZone = floor_zero.get_node("HouseGroundZone") as InteriorZone
	var upper_zone: InteriorZone = floor_one.get_node("HouseUpperZone") as InteriorZone
	var manager: FloorManager = world.get_node("FloorManager") as FloorManager
	# Floor changes reset TileMapLayer.modulate. The manager must reconcile the
	# interior state even if the original Area2D enter signal was missed.
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(house_inside))
	ground_zone._tracked_player = null
	ground_zone.monitoring = false
	roof.modulate = Color.WHITE
	manager.switch_player_to_floor(1, player.global_position)
	manager.switch_player_to_floor(0, player.global_position)
	await get_tree().create_timer(ground_zone.fade_duration + 0.1).timeout
	_check(roof.modulate.a < 0.05, "Cambiar de planta resincroniza el tejado si se perdió la señal de entrada")
	ground_zone.monitoring = true
	# Simulate a missed re-entry signal while the player remains physically inside
	# the Area2D; the overlap reconciliation should reacquire the player.
	ground_zone._tracked_player = null
	roof.modulate = Color.WHITE
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(ground_zone.fade_duration + 0.1).timeout
	_check(roof.modulate.a < 0.05, "La zona recupera al jugador si ya solapa pero falta body_entered")
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(9, 0)))
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(ground_zone.fade_duration + 0.1).timeout
	# Exercise the real Area2D overlap signals before the direct state-transition
	# checks below, so the suite covers the live physics path as well.
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(9, 0)))
	player.velocity = Vector2.ZERO
	for _frame in range(3):
		await get_tree().physics_frame
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(house_inside))
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(ground_zone.fade_duration + 0.1).timeout
	_check(roof.modulate.a < 0.05, "La señal física de entrada desvanece el tejado en planta baja sin subir antes")
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(9, 0)))
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(ground_zone.fade_duration + 0.1).timeout
	_check(roof.modulate.a > 0.95, "La señal física de salida restaura el tejado en planta baja")
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(house_inside))
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(ground_zone.fade_duration + 0.1).timeout
	_check(roof.modulate.a < 0.05, "Reentrar físicamente en planta baja vuelve a desvanecer el tejado")
	manager.switch_player_to_floor(1, player.global_position)
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(upper_zone.fade_duration + 0.1).timeout
	manager.switch_player_to_floor(0, player.global_position)
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(ground_zone.fade_duration + 0.1).timeout
	_check(roof.modulate.a < 0.05, "El tejado vuelve a desvanecerse al bajar si el jugador sigue dentro")
	roof.modulate = Color.WHITE # Simula FloorLevel.set_active_floor() restaurando el alfa.
	await get_tree().create_timer(ground_zone.fade_duration + 0.1).timeout
	_check(roof.modulate.a < 0.05, "La zona recupera el tejado si otro sistema restablece su alfa")
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(9, 0)))
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(ground_zone.fade_duration + 0.1).timeout

	var doorway_exterior := Vector2i(3, 0)
	_check(not floor_zero.room_grid.is_interior_world_cell(doorway_exterior), "La celda exterior junto a la puerta sigue clasificada como exterior")
	ground_zone.monitoring = false
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(doorway_exterior))
	player.velocity = Vector2.ZERO
	ground_zone.call("_on_body_entered", player)
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(3, -2)))
	await get_tree().create_timer(ground_zone.fade_duration + 0.1).timeout
	_check(roof.modulate.a < 0.05, "Entrar desde la celda exterior y cruzar el umbral desvanece el tejado")
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(3, 0)))
	ground_zone.call("_on_body_exited", player)
	ground_zone.monitoring = true
	await get_tree().create_timer(0.3).timeout
	_check(roof.modulate.a > 0.95, "Salir de la zona después de entrar por el umbral restaura el tejado")

	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(house_inside))
	player.velocity = Vector2.ZERO
	await get_tree().physics_frame
	await get_tree().create_timer(ground_zone.fade_duration + 0.1).timeout
	_check(roof.modulate.a < 0.05, "Entrar en una habitación de planta baja desvanece el tejado superior")
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(0, 0)))
	await get_tree().physics_frame
	for _frame in range(18):
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	_check(roof.modulate.a > 0.95, "Salir de la habitación restaura la opacidad del tejado (alpha=%.3f)" % roof.modulate.a)

	_check(not floor_one.ground_layer.visible and not floor_one.y_sort_root.visible, "El contenido de la planta superior queda oculto en planta baja")
	_check(floor_one.roof_layer.visible, "El tejado superior permanece visible para poder fundirse al entrar")
	upper_zone.monitoring = false
	manager.switch_player_to_floor(1, player.global_position)
	_check(floor_one.ground_layer.visible and floor_one.y_sort_root.visible, "El contenido de la planta superior se muestra al subir")
	player.global_position = floor_one.ground_layer.to_global(floor_one.ground_layer.map_to_local(house_inside))
	upper_zone.call("_on_body_entered", player)
	await get_tree().create_timer(upper_zone.fade_duration + 0.1).timeout
	_check(roof.modulate.a < 0.05, "Entrar en la planta superior también oculta el tejado")
	ground_zone.call("_update_roof_for_player", player)
	await get_tree().create_timer(0.05).timeout
	_check(roof.modulate.a < 0.05, "La zona de planta baja no revierte el tejado mientras el jugador está arriba")
	upper_zone.call("_on_body_exited", player)
	await get_tree().create_timer(0.05).timeout
	_check(roof.modulate.a < 0.05, "Salir por una ventana no restaura el tejado mientras el centro siga dentro")
	player.global_position = floor_one.ground_layer.to_global(floor_one.ground_layer.map_to_local(Vector2i(4, 0)))
	await get_tree().create_timer(upper_zone.fade_duration + 0.1).timeout
	_check(roof.modulate.a > 0.95, "Cruzar al exterior por la ventana restaura el tejado")
	upper_zone.call("_on_body_entered", player)
	player.global_position = floor_one.ground_layer.to_global(floor_one.ground_layer.map_to_local(house_inside))
	await get_tree().create_timer(upper_zone.fade_duration + 0.1).timeout
	_check(roof.modulate.a < 0.05, "Volver a entrar desde la ventana desvanece el tejado")
	upper_zone.call("_on_body_exited", player)
	player.global_position = floor_one.ground_layer.to_global(floor_one.ground_layer.map_to_local(Vector2i(4, 0)))
	await get_tree().create_timer(upper_zone.fade_duration + 0.1).timeout
	_check(roof.modulate.a > 0.95, "El tejado queda visible al salir de nuevo por la ventana")
	upper_zone.monitoring = true
	# Repeat the window return with actual physics signals, so the visual failure
	# reported by the player cannot pass solely through manually invoked callbacks.
	player.global_position = floor_one.ground_layer.to_global(floor_one.ground_layer.map_to_local(Vector2i(9, 0)))
	for _frame in range(3):
		await get_tree().physics_frame
	player.global_position = floor_one.ground_layer.to_global(floor_one.ground_layer.map_to_local(house_inside))
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(upper_zone.fade_duration + 0.1).timeout
	_check(roof.modulate.a < 0.05, "La señal física de reentrada por ventana desvanece el tejado")
	player.global_position = floor_one.ground_layer.to_global(floor_one.ground_layer.map_to_local(Vector2i(9, 0)))
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(upper_zone.fade_duration + 0.1).timeout
	_check(roof.modulate.a > 0.95, "La señal física de salida por ventana restaura el tejado")
	player.global_position = floor_one.ground_layer.to_global(floor_one.ground_layer.map_to_local(house_inside))
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(upper_zone.fade_duration + 0.1).timeout
	_check(roof.modulate.a < 0.05, "Una segunda reentrada física por ventana vuelve a desvanecer el tejado")
	player.global_position = floor_one.ground_layer.to_global(floor_one.ground_layer.map_to_local(Vector2i(9, 0)))
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(upper_zone.fade_duration + 0.1).timeout
	manager.switch_player_to_floor(0, player.global_position)

	world.call("set_edge_walls_enabled", true)
	await get_tree().process_frame
	var walls_n := floor_zero.y_sort_root.get_node("WallsN") as CanvasItem
	var walls_w := floor_zero.y_sort_root.get_node("WallsW") as CanvasItem
	_check(walls_n.material is ShaderMaterial and walls_w.material is ShaderMaterial, "WallsN/W reciben el shader cutaway en modo aristas")
	var edge_sprite := walls_w.get_child(0) as CanvasItem if walls_w.get_child_count() > 0 else null
	_check(edge_sprite != null and edge_sprite.material == floor_zero.walls_layer.material, "Cada sprite de arista comparte el cutaway de los muros legacy")
	world.queue_free()
	await get_tree().process_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		_passes += 1
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
