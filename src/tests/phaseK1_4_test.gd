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
	# V3-R8: hueco de escalera en la planta superior (no una baldosa sobre los
	# peldaños). El rellano de salida (2,-4) conserva suelo.
	_check(
		floor_one.ground_layer.get_cell_source_id(Vector2i(2, -3)) == -1
			and floor_one.ground_layer.get_cell_source_id(Vector2i(2, -2)) == -1,
		"La planta superior deja un hueco real sobre el tramo de escalera"
	)
	_check(
		floor_one.ground_layer.get_cell_source_id(Vector2i(2, -4)) != -1,
		"La celda de salida de la escalera conserva suelo como rellano"
	)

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
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(-2, 6)))
	await get_tree().physics_frame
	for _frame in range(18):
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	_check(roof.modulate.a > 0.95, "Salir de la habitación restaura la opacidad del tejado (alpha=%.3f)" % roof.modulate.a)

	var cutaway_mat: ShaderMaterial = floor_zero.get_wall_cutaway_material()
	_check(
		cutaway_mat != null and cutaway_mat.get_shader_parameter("cutaway_enabled") == false,
		"Fuera del edificio el cutaway de muros está apagado"
	)

	# V3-R5: fuera del edificio se ve el edificio completo, incluida la planta
	# superior y su tejado. El recorte se aplica solo dentro del edificio ocupado.
	_check(is_equal_approx(floor_zero.roof_layer.position.y, -IsoConfig.LEVEL_HEIGHT_PX), "El tejado del bar corona sus muros (una planta)")
	_check(is_equal_approx(floor_one.roof_layer.global_position.y, -2.0 * IsoConfig.LEVEL_HEIGHT_PX), "El tejado de la casa corona la planta superior")
	# Cada planta tiene una banda de z propia: su suelo debe quedar por encima
	# de los muros y el tejado de la planta inferior, o la habitación superior
	# aparece como un agujero negro (V3-R6).
	_check(floor_zero.roof_layer.z_index == IsoConfig.ROOF_Z_OFFSET, "El tejado del bar usa la banda z de la planta 0 (z=%d)" % floor_zero.roof_layer.z_index)
	_check(floor_one.roof_layer.z_index == IsoConfig.FLOOR_Z_STRIDE + IsoConfig.WALL_Z_STEP + IsoConfig.ROOF_Z_OFFSET, "El tejado de la casa queda sobre los muros de la planta 1 y bajo la planta 2 (z=%d)" % floor_one.roof_layer.z_index)
	_check(floor_one.ground_layer.z_index > floor_zero.roof_layer.z_index, "El suelo de la planta 1 se dibuja por encima del tejado de la planta 0 (z=%d)" % floor_one.ground_layer.z_index)
	_check(floor_one.y_sort_root.z_index > floor_one.ground_layer.z_index, "Muros y muebles de la planta 1 van sobre su suelo (z=%d)" % floor_one.y_sort_root.z_index)
	var upper_walls_n: Node = floor_one.get_node_or_null("YSortRoot/WallsN")
	var piece_z: int = 0
	if upper_walls_n != null:
		for child: Node in upper_walls_n.get_children():
			if child is Polygon2D:
				piece_z = (child as Polygon2D).z_index
				break
	_check(upper_walls_n != null and piece_z == 0, "Las piezas de muro no duplican el z de su capa (z=%d)" % piece_z)
	_check(floor_one.ground_layer.visible and floor_one.y_sort_root.visible, "Fuera del edificio se ve la planta superior")
	_check(floor_zero.roof_layer.visible and floor_one.roof_layer.visible, "Fuera se ven los tejados de las dos casas")

	# Dentro de la casa en planta baja: se oculta solo la planta superior de la casa.
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(house_inside))
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(0.1).timeout
	_check(not floor_one.ground_layer.visible and not floor_one.y_sort_root.visible, "Dentro en planta baja se oculta la planta superior del edificio ocupado")
	_check(
		cutaway_mat.get_shader_parameter("cutaway_enabled") == true,
		"Dentro del edificio el cutaway de muros se activa"
	)

	# Dentro del bar: la casa vecina conserva su planta superior y su tejado.
	var bar_zone: InteriorZone = floor_zero.get_node("BarInteriorZone") as InteriorZone
	var bar_roof: TileMapLayer = floor_zero.roof_layer
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(-9, -3)))
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(bar_zone.fade_duration + 0.1).timeout
	_check(bar_zone.is_occupied() and not ground_zone.is_occupied(), "La zona del bar toma el relevo al entrar")
	_check(floor_one.ground_layer.visible and floor_one.y_sort_root.visible, "Entrar en el bar no oculta la planta superior de la casa")
	_check(roof.modulate.a > 0.95, "Entrar en el bar no desvanece el tejado de la casa")
	_check(bar_roof.modulate.a < 0.05, "Entrar en el bar desvanece solo el tejado del bar")

	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(0, 0)))
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(bar_zone.fade_duration + 0.1).timeout
	_check(bar_roof.modulate.a > 0.95, "Salir del bar restaura su tejado")

	upper_zone.monitoring = false
	manager.auto_fall_enabled = false
	manager.switch_player_to_floor(1, player.global_position)
	_check(floor_one.ground_layer.visible and floor_one.y_sort_root.visible, "El contenido de la planta superior se muestra al subir")
	_check(floor_zero.roof_layer.visible, "Subir de planta no oculta el tejado de las otras casas")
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
	manager.auto_fall_enabled = true
	manager.switch_player_to_floor(0, player.global_position)

	# Salir por la ventana de la planta 1 sin suelo debajo debe hacer caer al jugador a la planta 0
	# y permitirle volver a entrar por la puerta de abajo sin quedar atrapado en el aire.
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(4, -1)))
	manager.switch_player_to_floor(1, player.global_position)
	for _frame in range(3):
		await get_tree().physics_frame
	_check(player.current_floor == 1, "Dentro de la planta 1 el jugador permanece sostenido en planta 1")
	player.global_position = floor_one.ground_layer.to_global(floor_one.ground_layer.map_to_local(Vector2i(4, 0)))
	var fall_started: bool = false
	var fall_frames: int = 0
	var max_fall_height: float = 0.0
	while fall_frames < 180:
		await get_tree().physics_frame
		fall_frames += 1
		if manager.is_falling():
			fall_started = true
			max_fall_height = maxf(max_fall_height, player.get_visual_height_offset())
		elif fall_started:
			break
	_check(fall_started, "Salir por la ventana superior inicia una caída")
	_check(max_fall_height > 20.0, "La caída desplaza al jugador visualmente hacia abajo")
	_check(fall_frames > 10, "La caída se anima durante varios fotogramas, no es instantánea")
	_check(
		player.current_floor == 0 and manager.get_active_floor_index() == 0,
		"Al terminar la caída el jugador está en la planta 0"
	)
	_check(
		absf(player.get_visual_height_offset()) < 0.01,
		"Al aterrizar la altura visual vuelve a cero (sin salto)"
	)
	await get_tree().create_timer(ground_zone.fade_duration + 0.1).timeout
	_check(roof.modulate.a > 0.95, "Al caer desde la ventana superior a la calle el tejado se restaura")
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(house_inside))
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(ground_zone.fade_duration + 0.1).timeout
	_check(roof.modulate.a < 0.05, "Tras caer a planta 0 el jugador puede volver a entrar en la casa y ocultar el tejado")
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(0, 0)))
	for _frame in range(3):
		await get_tree().physics_frame

	# V3-R6: las escaleras se recorren caminando, sin [E], y no teletransportan.
	var stairs_up: StairsInteractable = floor_zero.get_node("YSortRoot/StairsUp") as StairsInteractable
	var stairs_down: StairsInteractable = floor_one.get_node("YSortRoot/StairsDown") as StairsInteractable
	_check(stairs_up != null and stairs_down != null, "El mundo de prueba conecta rampas físicas en ambas plantas")
	# V3-R10: la escalera es interior. Solo se dibuja el tramo de la planta
	# activa; así, desde la calle, la rampa alta no cuelga de la fachada.
	var stairs_up_visual: Node2D = stairs_up.get_visual_root() if stairs_up != null else null
	var stairs_down_visual: Node2D = stairs_down.get_visual_root() if stairs_down != null else null
	_check(
		player.current_floor == 0 and stairs_up_visual != null and stairs_up_visual.visible
		and stairs_down_visual != null and not stairs_down_visual.visible,
		"En planta 0 se ve la rampa baja y se oculta la alta (sin escalera exterior)"
	)
	# V3-R10: la cámara vive en un padre estable. Si colgara del jugador, el
	# reparentado al cambiar de planta reiniciaría su suavizado y daría un tirón.
	var camera: Camera2D = get_viewport().get_camera_2d()
	var camera_parent: Node = camera.get_parent() if camera != null else null
	_check(
		camera != null and camera_parent != null and camera_parent != player,
		"La cámara cuelga de un padre estable, no del jugador que cambia de planta"
	)
	manager.auto_fall_enabled = true
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(2, -2)))
	player.velocity = Vector2.ZERO
	for _frame in range(3):
		await get_tree().physics_frame
	_check(player.current_floor == 0, "La rampa de subida arranca en planta 0")
	stairs_up.interact(player)
	await get_tree().physics_frame
	_check(player.current_floor == 0, "Pulsar [E] en la rampa no teletransporta")

	# La altura visual debe crecer con el avance, no saltar de golpe.
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(2, -3)))
	player.velocity = Vector2.ZERO
	for _frame in range(4):
		await get_tree().physics_frame
	# Dejar correr al menos un `_process` completo: la revelación se calcula ahí
	# y no debe depender del orden entre física y proceso.
	await get_tree().process_frame
	await get_tree().process_frame
	var ascend_height: float = player.get_visual_height_offset()
	_check(player.current_floor == 0, "A mitad de rampa el jugador sigue en planta 0")
	_check(ascend_height < -24.0, "La rampa sube gradualmente (altura visual negativa)")
	_check(
		stairs_up.get_progress() > 0.25 and stairs_up.get_progress() < 0.85,
		"El jugador avanza por el tramo intermedio de la rampa"
	)
	# V3-R8: peldaños con volumen real, no una baldosa plana.
	_check(
		stairs_up.get_visual_polygon_count() >= stairs_up.step_count * 3,
		"La escalera construye huellas, contrahuellas y perfil lateral (polígonos=%d)" % stairs_up.get_visual_polygon_count()
	)
	_check(
		stairs_up.get_visual_height_px() > IsoConfig.LEVEL_HEIGHT_PX,
		"La escalera dibuja altura real de más de una planta (%.1f px)" % stairs_up.get_visual_height_px()
	)
	_check(
		stairs_up.get_visual_root() != null and stairs_up.get_visual_root().z_index == 1500,
		"Durante la subida la escalera se dibuja sobre el suelo que se revela"
	)
	_check(player.z_index == 2000, "Durante la subida el jugador se dibuja sobre la planta revelada")
	# V3-R8: la planta superior aparece gradualmente, no de golpe.
	_check(
		floor_one.visible and floor_one.get_climb_reveal() > 0.05 and floor_one.get_climb_reveal() < 0.95,
		"A media subida la planta superior se revela parcialmente (alpha=%.2f)" % floor_one.get_climb_reveal()
	)
	# V3-R9: la planta que se deja también se funde, pero solo la vivienda.
	_check(
		floor_zero.get_climb_reveal() > 0.05 and floor_zero.get_climb_reveal() < 0.95,
		"A media subida la planta baja también se funde (alpha=%.2f)" % floor_zero.get_climb_reveal()
	)
	_check(
		floor_zero.is_climb_mask_enabled() and floor_zero.get_climb_footprint().has_point(Vector2i(2, -3)),
		"El fundido de la planta baja se limita a la vivienda (calle intacta)"
	)
	# V3-R9: el mobiliario de dentro también se funde; lo de la calle no.
	var inside_alpha: float = -1.0
	var outside_alpha: float = -1.0
	var footprint: Rect2i = floor_zero.get_climb_footprint()
	for child: Node in floor_zero.y_sort_root.get_children():
		if child is PlayerController or child is StairsInteractable:
			continue
		if child.name == &"WallsLayer" or child.name == &"WallsN" or child.name == &"WallsW":
			continue
		var node2d: Node2D = child as Node2D
		var item: CanvasItem = child as CanvasItem
		if node2d == null or item == null:
			continue
		var cell: Vector2i = floor_zero.ground_layer.local_to_map(node2d.position)
		if footprint.has_point(cell):
			if inside_alpha < 0.0:
				inside_alpha = item.modulate.a
		elif outside_alpha < 0.0:
			outside_alpha = item.modulate.a
	_check(
		inside_alpha >= 0.0 and inside_alpha < 0.95,
		"El mobiliario de la vivienda también se funde con la planta (alpha=%.2f)" % inside_alpha
	)
	_check(
		outside_alpha < 0.0 or outside_alpha > 0.95,
		"El mobiliario y objetos de la calle quedan intactos (alpha=%.2f)" % outside_alpha
	)
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(2, -4)))
	player.velocity = Vector2.ZERO
	var exit_local: Vector2 = player.position
	for _frame in range(4):
		await get_tree().physics_frame
	_check(
		player.current_floor == 1 and manager.get_active_floor_index() == 1,
		"Al llegar al extremo de la rampa se sube a planta 1"
	)
	_check(
		stairs_up_visual != null and not stairs_up_visual.visible
		and stairs_down_visual != null and stairs_down_visual.visible,
		"Al subir se oculta la rampa baja y se muestra la alta (sin pop de geometría)"
	)
	_check(
		camera != null and camera.get_parent() == camera_parent and camera.get_parent() != player,
		"Al cambiar de planta la cámara conserva su padre estable (sin reiniciar suavizado)"
	)
	_check(
		player.position.distance_to(exit_local) < 1.0,
		"El cambio de planta conserva la posición local (sin salto)"
	)
	_check(
		absf(player.get_visual_height_offset()) < 0.01,
		"Al cambiar de planta la altura visual vuelve a cero (sin salto)"
	)
	_check(
		player.z_index == 0 and stairs_up.get_visual_root().z_index == -1,
		"Al terminar la subida jugador y escalera vuelven al orden normal de dibujo"
	)
	for _frame in range(6):
		await get_tree().physics_frame
	_check(player.current_floor == 1, "El jugador no cae al pasar por el extremo de la rampa")

	# Entrar directamente en el tercer escalón desde un lateral no debe subir.
	manager.switch_player_to_floor(0, floor_one.ground_layer.to_global(floor_one.ground_layer.map_to_local(Vector2i(0, 0))))
	player.velocity = Vector2.ZERO
	for _frame in range(3):
		await get_tree().physics_frame
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(2, -4)))
	player.velocity = Vector2.ZERO
	for _frame in range(5):
		await get_tree().physics_frame
	_check(player.current_floor == 0, "Entrar directamente en el tercer escalón no teletransporta")
	_check(
		absf(player.get_visual_height_offset()) < 0.01,
		"La entrada lateral no aplica la altura del tramo alto"
	)
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(0, 0)))
	for _frame in range(3):
		await get_tree().physics_frame

	# Bajada: se entra por arriba y la altura visual baja hasta la planta 0.
	manager.switch_player_to_floor(1, floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(2, -4))))
	player.velocity = Vector2.ZERO
	for _frame in range(3):
		await get_tree().physics_frame
	_check(player.current_floor == 1, "La rampa de bajada arranca en planta 1")
	player.global_position = floor_one.ground_layer.to_global(floor_one.ground_layer.map_to_local(Vector2i(2, -3)))
	player.velocity = Vector2.ZERO
	for _frame in range(4):
		await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_check(player.current_floor == 1, "A mitad de la rampa de bajada el jugador sigue en planta 1")
	_check(player.get_visual_height_offset() > 24.0, "La rampa de bajada desciende gradualmente")
	_check(
		floor_zero.get_climb_reveal() > 0.05 and floor_zero.get_climb_reveal() < 0.95,
		"Al bajar, la planta inferior aparece gradualmente (alpha=%.2f)" % floor_zero.get_climb_reveal()
	)
	_check(
		floor_one.get_climb_reveal() > 0.05 and floor_one.get_climb_reveal() < 0.95,
		"Al bajar, la planta superior también se funde (alpha=%.2f)" % floor_one.get_climb_reveal()
	)
	_check(
		floor_zero.is_climb_mask_enabled() and floor_zero.get_climb_footprint().has_point(Vector2i(2, -3)),
		"El fundido de bajada también se limita a la vivienda"
	)
	# El hueco de la escalera no debe disparar la caída automática: la rampa
	# sostiene al jugador mientras recorre el tramo.
	for _frame in range(36):
		await get_tree().physics_frame
	_check(
		player.current_floor == 1 and not manager.is_falling(),
		"La escalera sostiene al jugador sobre el hueco (no cae al descender)"
	)
	player.global_position = floor_one.ground_layer.to_global(floor_one.ground_layer.map_to_local(Vector2i(2, -2)))
	player.velocity = Vector2.ZERO
	var down_exit_local: Vector2 = player.position
	for _frame in range(4):
		await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_check(
		player.current_floor == 0 and manager.get_active_floor_index() == 0,
		"Al llegar al extremo de bajada se vuelve a planta 0"
	)
	_check(
		stairs_up_visual != null and stairs_up_visual.visible
		and stairs_down_visual != null and not stairs_down_visual.visible,
		"Al bajar se vuelve a mostrar la rampa baja y se oculta la alta"
	)
	_check(
		player.position.distance_to(down_exit_local) < 1.0,
		"La bajada conserva la posición local (sin salto)"
	)
	_check(
		absf(player.get_visual_height_offset()) < 0.01,
		"Al terminar la bajada la altura visual vuelve a cero"
	)
	_check(
		is_equal_approx(floor_zero.get_climb_reveal(), 1.0)
		and is_equal_approx(floor_one.get_climb_reveal(), 1.0),
		"Al terminar la bajada ambas plantas vuelven a opacas (sin fundido residual)"
	)

	# Recorrido real: mantener la dirección de la rampa mueve al jugador con
	# física normal y dispara el cambio de planta sin pulsar [E].
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(2, -2)))
	player.velocity = Vector2.ZERO
	for _frame in range(3):
		await get_tree().physics_frame
	Input.action_press(&"move_up")
	Input.action_press(&"move_right")
	var walked_up: bool = false
	var saw_ascent_height: bool = false
	for _frame in range(150):
		await get_tree().physics_frame
		if player.get_visual_height_offset() < -10.0:
			saw_ascent_height = true
		if player.current_floor == 1:
			walked_up = true
			break
	Input.action_release(&"move_up")
	Input.action_release(&"move_right")
	_check(walked_up, "Caminar por la rampa sube a planta 1 sin [E]")
	_check(saw_ascent_height, "Durante el recorrido real la altura sube de forma progresiva")
	for _frame in range(6):
		await get_tree().physics_frame
	Input.action_press(&"move_down")
	Input.action_press(&"move_left")
	var walked_down: bool = false
	var saw_descent_height: bool = false
	for _frame in range(160):
		await get_tree().physics_frame
		if player.get_visual_height_offset() > 10.0:
			saw_descent_height = true
		if player.current_floor == 0:
			walked_down = true
			break
	Input.action_release(&"move_down")
	Input.action_release(&"move_left")
	_check(walked_down, "Caminar por la rampa baja a planta 0 sin [E]")
	_check(saw_descent_height, "Durante el recorrido real de bajada la altura desciende de forma progresiva")

	# V3-R8: cono de visión y memoria visual (comportamiento tipo PZ, código
	# propio): lo visto se recuerda unos segundos y después se apaga.
	var perception: PerceptionSystem = world.get_node_or_null("Perception") as PerceptionSystem
	_check(perception != null, "El mundo conecta el sistema de percepción y memoria")
	if perception != null:
		# V3-R9: el velo depende de la luz ambiental. De día el mundo se ve; de
		# noche oscurece, pero sin borrarlo como una noche permanente.
		var previous_hour: int = GameTime.hour
		GameTime.hour = 12
		for _frame in range(3):
			await get_tree().process_frame
		perception.refresh_ambient_darkness()
		var day_darkness: float = perception.get_effective_darkness()
		_check(day_darkness < 0.20, "A mediodía el velo de percepción es leve (%.2f)" % day_darkness)
		GameTime.hour = 22
		for _frame in range(3):
			await get_tree().process_frame
		perception.refresh_ambient_darkness()
		var night_darkness: float = perception.get_effective_darkness()
		_check(
			night_darkness > day_darkness + 0.15 and night_darkness < 0.85,
			"De noche el velo oscurece sin borrar el mundo (día=%.2f noche=%.2f)" % [day_darkness, night_darkness]
		)
		GameTime.hour = previous_hour
		for _frame in range(3):
			await get_tree().process_frame
		perception.refresh_ambient_darkness()
		player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(-2, 6)))
		player.velocity = Vector2.ZERO
		for _frame in range(3):
			await get_tree().physics_frame
		var look := Vector2(32.0, -16.0)
		player.aim_override = look
		for _frame in range(4):
			await get_tree().process_frame
		perception.force_update()
		_check(perception.get_visible_cell_count() > 0, "El cono de visión revela celdas del mundo")
		var player_cell: Vector2i = floor_zero.ground_layer.local_to_map(
			floor_zero.ground_layer.to_local(player.global_position)
		)
		var target_cell: Vector2i = player_cell
		var target_found: bool = false
		for _y in range(player_cell.y - 5, player_cell.y + 6):
			for _x in range(player_cell.x - 5, player_cell.x + 6):
				var candidate := Vector2i(_x, _y)
				if absi(candidate.x - player_cell.x) + absi(candidate.y - player_cell.y) < 3:
					continue
				if perception.get_cell_visibility(candidate) > 0.99:
					target_cell = candidate
					target_found = true
					break
			if target_found:
				break
		_check(target_found, "Hay celdas visibles fuera del radio de percepción cercana")
		if target_found:
			var old_hold: float = perception.memory_hold_seconds
			var old_fade: float = perception.memory_fade_seconds
			perception.memory_hold_seconds = 0.30
			perception.memory_fade_seconds = 0.20
			player.aim_override = -look
			for _frame in range(4):
				await get_tree().process_frame
			perception.force_update()
			await get_tree().create_timer(0.05).timeout
			var remembered: float = perception.get_cell_visibility(target_cell)
			_check(
				remembered > 0.05 and remembered < 0.99,
				"Al apartar la vista la celda queda en memoria (valor=%.2f)" % remembered
			)
			await get_tree().create_timer(0.65).timeout
			perception.force_update()
			_check(
				perception.get_cell_visibility(target_cell) <= 0.01,
				"La memoria se desvanece a negro tras unos segundos"
			)
			perception.memory_hold_seconds = old_hold
			perception.memory_fade_seconds = old_fade
		player.aim_override = Vector2.ZERO

	# V3-R12 (K1.5-D12): cutaway estilo Project Zomboid. Al pasar por detrás de
	# la casa se quita el tejado y se cortan los muros por encima de la línea de
	# los pies, pero se conservan el suelo y el mobiliario: la casa sigue
	# leyéndose como casa y el jugador se ve.
	var floor_cell := Vector2i(3, -3)
	var floor_source: int = floor_zero.ground_layer.get_cell_source_id(floor_cell)
	var floor_atlas: Vector2i = floor_zero.ground_layer.get_cell_atlas_coords(floor_cell)
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(3, -6)))
	player.velocity = Vector2.ZERO
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(ground_zone.fade_duration + 0.1).timeout
	var roof_mat: ShaderMaterial = roof.material as ShaderMaterial
	var bar_roof_mat: ShaderMaterial = bar_roof.material as ShaderMaterial
	var cut_y: float = player.global_position.y + FloorManager.OCCLUSION_CUT_OFFSET
	var legacy_wall_mat: ShaderMaterial = floor_zero.walls_layer.material as ShaderMaterial
	_check(ground_zone.is_occluding_player(player), "Detrás de la casa la zona detecta que el edificio tapa al jugador")
	_check(
		cutaway_mat != null
			and bool(cutaway_mat.get_shader_parameter("slice_enabled"))
			and bool(cutaway_mat.get_shader_parameter("slice_height_mode"))
			and absf(float(cutaway_mat.get_shader_parameter("slice_keep_frac")) - FloorLevel.WALL_CUT_KEEP_FRACTION) < 0.001,
		"Detrás de la casa los muros se cortan a una altura uniforme (plano horizontal)"
	)
	_check(
		legacy_wall_mat != null
			and bool(legacy_wall_mat.get_shader_parameter("slice_enabled"))
			and not bool(legacy_wall_mat.get_shader_parameter("slice_height_mode"))
			and absf(float(legacy_wall_mat.get_shader_parameter("slice_cut_y")) - cut_y) < 1.0,
		"El TileMapLayer legacy conserva el corte por línea de pantalla"
	)
	_check(
		roof_mat != null
			and bool(roof_mat.get_shader_parameter("occlusion_mask_enabled"))
			and float(roof_mat.get_shader_parameter("occlusion_visible")) == 0.0,
		"El tejado de la casa desaparece sobre su huella"
	)
	_check(
		not floor_one.ground_layer.visible and not floor_one.y_sort_root.visible,
		"La planta alta se oculta para no tapar al jugador"
	)
	_check(floor_zero.ground_layer.visible, "El suelo de la planta baja se conserva")
	_check(
		floor_zero.ground_layer.get_cell_source_id(floor_cell) == floor_source
			and floor_zero.ground_layer.get_cell_atlas_coords(floor_cell) == floor_atlas,
		"El suelo de la casa se conserva (no se sustituye por la calle)"
	)
	# La puerta es un sprite de altura completa: no debe sobresalir del zócalo.
	var house_door: DoorInteractable = null
	for child: Node in floor_zero.y_sort_root.get_children():
		if child is DoorInteractable:
			var door_cell: Vector2i = floor_zero.ground_layer.local_to_map(
				floor_zero.ground_layer.to_local(child.global_position)
			)
			if door_cell == Vector2i(3, -1):
				house_door = child
	_check(
		house_door != null and not house_door.get_node("Sprite2D").visible,
		"La puerta del edificio cortado se oculta (no flota sobre el zócalo)"
	)
	# La ventana también mide 96 px y no cabe en el zócalo cortado: debe ocultarse.
	var house_window: WindowInteractable = null
	for child: Node in floor_zero.y_sort_root.get_children():
		if child is WindowInteractable:
			var win_cell: Vector2i = floor_zero.ground_layer.local_to_map(
				floor_zero.ground_layer.to_local(child.global_position)
			)
			if win_cell == Vector2i(5, -1):
				house_window = child
	_check(
		house_window != null and not house_window.get_node("Sprite2D").visible,
		"La ventana del edificio cortado se oculta (su sprite no cabe en el zócalo)"
	)
	_check(roof.modulate.a > 0.95, "El tejado conserva su modulate; la ocultación es del shader")
	_check(cutaway_mat.get_shader_parameter("cutaway_enabled") == false, "Detrás de la casa NO se abre el recorte interior")
	# El lateral oeste también debe cortar los muros.
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(1, -6)))
	player.velocity = Vector2.ZERO
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(ground_zone.fade_duration + 0.1).timeout
	_check(ground_zone.is_occluding_player(player), "También por el lateral oeste se detecta la oclusión")
	_check(
		bool(cutaway_mat.get_shader_parameter("slice_enabled"))
			and bool(cutaway_mat.get_shader_parameter("slice_height_mode")),
		"El lateral oeste también corta el muro con el mismo plano horizontal"
	)
	_check(
		not floor_one.ground_layer.visible and roof.modulate.a > 0.95,
		"El lateral oeste mantiene el cutaway sin fundir el tejado"
	)
	# La esquina noreste también debe cubrirse: el alero y las piezas de muro
	# sobresalen del rombo teórico y dejaban al jugador medio tapado.
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(6, -6)))
	player.velocity = Vector2.ZERO
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(0.25).timeout
	_check(
		ground_zone.is_occluding_player(player)
			and bool(cutaway_mat.get_shader_parameter("slice_enabled")),
		"La esquina noreste también corta el edificio"
	)
	# D15: delante de la fachada ya no hace falta entrar para ver el interior.
	# El edificio no tapa al jugador (no hay oclusión), pero al estar cerca se
	# abre en corte por proximidad. El interior se revela también en la máscara
	# de percepción para que los muebles no dependan del cono de visión.
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(3, 0)))
	player.velocity = Vector2.ZERO
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(ground_zone.fade_duration + 0.1).timeout
	if perception != null:
		perception.force_update()
	_check(not ground_zone.is_occluding_player(player), "Delante de la fachada el edificio no tapa al jugador")
	_check(ground_zone.is_revealable(player), "Delante de la fachada el edificio se abre por proximidad (D15)")
	_check(
		bool(cutaway_mat.get_shader_parameter("slice_enabled")),
		"Delante de la fachada también se corta para poder ver el interior sin entrar"
	)
	_check(
		bool(roof_mat.get_shader_parameter("occlusion_mask_enabled"))
			and float(roof_mat.get_shader_parameter("occlusion_visible")) == 0.0,
		"Delante de la fachada el tejado se oculta sobre su huella"
	)
	_check(
		not floor_one.ground_layer.visible and not floor_one.y_sort_root.visible,
		"Delante de la fachada la planta alta no tapa el interior de la baja"
	)
	_check(
		house_window != null and not house_window.get_node("Sprite2D").visible,
		"La ventana también se oculta en el corte por proximidad"
	)
	_check(
		perception != null and perception.get_cell_visibility(Vector2i(3, -3)) > 0.99,
		"El interior de la casa se considera visible desde fuera sin haber entrado"
	)
	_check(cutaway_mat.get_shader_parameter("cutaway_enabled") == false, "Delante de la fachada los muros no usan el recorte interior")
	_check(
		house_door != null and not house_door.get_node("Sprite2D").visible,
		"La puerta se oculta también en el corte por proximidad"
	)
	# Desde el este el jugador tampoco queda tapado, pero el edificio sigue
	# estando cerca y debe abrirse igualmente.
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(7, -3)))
	player.velocity = Vector2.ZERO
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(0.25).timeout
	_check(
		not ground_zone.is_occluding_player(player) and ground_zone.is_revealable(player),
		"Desde el este el edificio se abre por proximidad aunque no tape al jugador"
	)
	_check(
		bool(cutaway_mat.get_shader_parameter("slice_enabled")),
		"Desde el este también se corta para ver el interior"
	)
	# Lejos de la casa el corte se cierra y vuelve a verse entera.
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(0, 6)))
	player.velocity = Vector2.ZERO
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(0.25).timeout
	_check(
		not ground_zone.is_revealable(player) and not bool(cutaway_mat.get_shader_parameter("slice_enabled")),
		"Lejos de la casa el corte por proximidad se desactiva"
	)
	_check(
		not bool(roof_mat.get_shader_parameter("occlusion_mask_enabled"))
			and floor_one.ground_layer.visible and floor_one.y_sort_root.visible,
		"Lejos de la casa vuelven el tejado y la planta alta"
	)
	_check(
		house_door != null and house_door.get_node("Sprite2D").visible,
		"La puerta vuelve a verse al cerrarse el corte"
	)
	_check(
		house_window != null and house_window.get_node("Sprite2D").visible,
		"La ventana vuelve a verse al cerrarse el corte"
	)
	# D16: si el jugador queda por encima de los muros de la planta baja, solo
	# debe desaparecer la parte de arriba. La planta baja conserva sus cuatro
	# paredes completas, su puerta y su ventana; el tejado de la planta alta se
	# oculta y el interior no se marca como conocido (sigue cerrado a ras de suelo).
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(0, -10)))
	player.velocity = Vector2.ZERO
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(0.25).timeout
	_check(
		ground_zone.is_occluding_player(player) and not ground_zone.is_revealable(player),
		"Desde muy atrás la casa tapa al jugador sin abrirse por proximidad"
	)
	_check(
		not floor_zero.wall_covers_player(player, ground_zone.footprint)
			and floor_one.wall_covers_player(player, ground_zone.footprint),
		"Solo los muros de la planta alta se cruzan con el sprite del jugador"
	)
	_check(manager.get_occlusion_from() == 1, "El corte empieza en la planta alta")
	_check(
		not bool(cutaway_mat.get_shader_parameter("slice_enabled")),
		"La planta baja no se corta cuando sus muros no llegan al jugador"
	)
	_check(
		house_door != null and house_door.get_node("Sprite2D").visible
			and house_window != null and house_window.get_node("Sprite2D").visible,
		"La puerta y la ventana de la planta baja se quedan visibles"
	)
	_check(
		not floor_one.ground_layer.visible and not floor_one.y_sort_root.visible,
		"La planta alta sí desaparece"
	)
	_check(
		roof_mat != null and bool(roof_mat.get_shader_parameter("occlusion_mask_enabled"))
			and float(roof_mat.get_shader_parameter("occlusion_visible")) == 0.0,
		"El tejado de la parte de arriba sigue oculto"
	)
	if perception != null:
		perception.force_update()
	_check(
		perception == null or perception.get_cell_visibility(Vector2i(3, -3)) > 0.99,
		"La planta baja que se ve desde arriba cuenta como conocida para la percepción"
	)
	# De vuelta cerca de la casa, la planta baja vuelve a cortarse: solo se
	# conserva entera cuando de verdad no llega a tapar al jugador.
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(3, -6)))
	player.velocity = Vector2.ZERO
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(0.25).timeout
	_check(
		manager.get_occlusion_from() == 0
			and bool(cutaway_mat.get_shader_parameter("slice_enabled")),
		"Cerca de la casa vuelve el corte completo desde la planta baja"
	)
	# El bar se detecta por su cuenta; la casa vecina sigue visible y entera.
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(-11, -7)))
	player.velocity = Vector2.ZERO
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(bar_zone.fade_duration + 0.1).timeout
	_check(bar_zone.is_occluding_player(player), "Detrás del bar su zona detecta la oclusión")
	_check(
		bool(cutaway_mat.get_shader_parameter("slice_enabled")),
		"Detrás del bar también se cortan los muros"
	)
	_check(
		bar_roof_mat != null and bool(bar_roof_mat.get_shader_parameter("occlusion_mask_enabled"))
			and float(bar_roof_mat.get_shader_parameter("occlusion_visible")) == 0.0,
		"El tejado del bar desaparece sobre su huella"
	)
	_check(bar_roof.modulate.a > 0.95, "El tejado del bar conserva su modulate")
	_check(
		floor_one.ground_layer.visible and floor_one.y_sort_root.visible
			and not bool(roof_mat.get_shader_parameter("occlusion_mask_enabled")),
		"El bar no oculta la casa vecina ni su planta alta"
	)
	# D15: el bar también se abre desde la calle (este) sin necesidad de entrar.
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(-6, -2)))
	player.velocity = Vector2.ZERO
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(bar_zone.fade_duration + 0.1).timeout
	_check(
		bar_zone.is_revealable(player) and not ground_zone.is_revealable(player),
		"Desde la calle solo se abre el bar cercano, no la casa"
	)
	_check(
		bool(cutaway_mat.get_shader_parameter("slice_enabled"))
			and bool(bar_roof_mat.get_shader_parameter("occlusion_mask_enabled")),
		"El bar cercano se corta y oculta su tejado para enseñar el interior"
	)
	_check(
		floor_one.ground_layer.visible and not bool(roof_mat.get_shader_parameter("occlusion_mask_enabled")),
		"El bar cercano no toca el tejado ni la planta alta de la casa"
	)
	# Dentro de la casa manda el recorte de interiores y el cutaway se apaga.
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(3, -3)))
	player.velocity = Vector2.ZERO
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(ground_zone.fade_duration + 0.1).timeout
	_check(
		ground_zone.is_occupied() and not bool(cutaway_mat.get_shader_parameter("slice_enabled")),
		"Dentro de la casa el cutaway de fuera está apagado"
	)
	_check(cutaway_mat.get_shader_parameter("cutaway_enabled") == true, "Dentro de la casa sigue activo el recorte interior")
	# V3-R13 (K1.5-D14): dentro de la casa el muro delantero se funde; la puerta
	# y la ventana son sprites aparte y deben acompañar ese fundido. Si no, la
	# puerta queda opaca sobre una pared casi transparente y parece flotar.
	var house_door_sprite: Sprite2D = null
	if house_door != null:
		house_door_sprite = house_door.get_node_or_null("Sprite2D") as Sprite2D
	_check(
		house_door_sprite != null and house_door_sprite.self_modulate.a < 0.7,
		"Dentro de la casa la puerta se funde con el muro delantero (no flota opaca)"
	)
	player.global_position = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(Vector2i(0, 0)))
	player.velocity = Vector2.ZERO
	for _frame in range(3):
		await get_tree().physics_frame
	await get_tree().create_timer(0.3).timeout
	_check(
		house_door_sprite != null and house_door_sprite.self_modulate.a > 0.99,
		"Al salir de la casa la puerta recupera su opacidad"
	)

	world.call("set_edge_walls_enabled", true)
	await get_tree().process_frame
	var walls_n := floor_zero.y_sort_root.get_node("WallsN") as CanvasItem
	var walls_w := floor_zero.y_sort_root.get_node("WallsW") as CanvasItem
	var upper_walls_n_item := floor_one.y_sort_root.get_node("WallsN") as CanvasItem
	_check(upper_walls_n_item != null and upper_walls_n_item.z_index == 0, "WallsN en planta 1 comparte z=0 dentro de YSortRoot para no tapar al jugador por delante")
	_check(walls_n.material is ShaderMaterial and walls_w.material is ShaderMaterial, "WallsN/W reciben el shader cutaway en modo aristas")
	var edge_sprite := walls_w.get_child(0) as CanvasItem if walls_w.get_child_count() > 0 else null
	_check(
		edge_sprite != null
			and edge_sprite.material is ShaderMaterial
			and edge_sprite.material.shader == floor_zero.walls_layer.material.shader
			and bool(edge_sprite.material.get_shader_parameter("slice_height_mode")),
		"Cada arista usa el mismo shader que el legacy, en modo corte por altura"
	)
	world.queue_free()
	await get_tree().process_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		_passes += 1
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)

