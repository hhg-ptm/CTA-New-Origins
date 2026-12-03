extends Node2D
## Captura reproducible para las puertas visuales (V3+). No forma parte del
## juego: instancia el mundo de prueba, coloca al jugador en una celda, elige
## planta y guarda un PNG. Variables de entorno:
##   CAPTURE_PATH, CAPTURE_CELL="x,y", CAPTURE_FLOOR, CAPTURE_ZOOM,
##   CAPTURE_FRAMES, CAPTURE_LEGACY=1, CAPTURE_HIDE_ROOF=1, CAPTURE_NO_WALLS=1

const WORLD_SCENE: PackedScene = preload("res://scenes/world/test_world.tscn")


func _ready() -> void:
	var world: Node2D = WORLD_SCENE.instantiate() as Node2D
	add_child(world)
	for _i in range(900):
		if world.has_method("get_player") and world.get_player() != null:
			break
		await get_tree().process_frame
	var player: PlayerController = world.get_player() as PlayerController
	var floor_zero: FloorLevel = world.get("_floor_0") as FloorLevel
	var floor_one: FloorLevel = world.get("_floor_1") as FloorLevel
	var cell := Vector2i(3, -8)
	if OS.get_environment("CAPTURE_CELL") != "":
		var parts: PackedStringArray = OS.get_environment("CAPTURE_CELL").split(",")
		if parts.size() == 2:
			cell = Vector2i(int(parts[0]), int(parts[1]))
	var world_pos: Vector2 = floor_zero.ground_layer.to_global(floor_zero.ground_layer.map_to_local(cell))
	var manager: FloorManager = world.get_node("FloorManager") as FloorManager
	var target_floor: int = int(OS.get_environment("CAPTURE_FLOOR")) if OS.get_environment("CAPTURE_FLOOR") != "" else 0
	var floor_ref: FloorLevel = floor_one if target_floor != 0 else floor_zero
	if target_floor != 0:
		manager.switch_player_to_floor(target_floor, world_pos)
	else:
		player.global_position = world_pos

	# Recorrido de rampa: entrar primero por la base para que el tramo sea
	# válido y después colocarse a media subida/bajada con altura progresiva.
	var ramp_entry: String = OS.get_environment("CAPTURE_RAMP_ENTRY")
	if ramp_entry != "":
		var entry_parts: PackedStringArray = ramp_entry.split(",")
		if entry_parts.size() == 2:
			var entry_cell := Vector2i(int(entry_parts[0]), int(entry_parts[1]))
			var entry_pos: Vector2 = floor_ref.ground_layer.to_global(floor_ref.ground_layer.map_to_local(entry_cell))
			player.global_position = entry_pos
			for _i in range(5):
				await get_tree().physics_frame
			player.global_position = floor_ref.ground_layer.to_global(floor_ref.ground_layer.map_to_local(cell))
			for _i in range(4):
				await get_tree().physics_frame
			print("[CaptureV3] ramp h=%.1f" % player.get_visual_height_offset())

	if OS.get_environment("CAPTURE_LEGACY") == "1":
		world.call("set_edge_walls_enabled", false)
	if OS.get_environment("CAPTURE_NO_WALLS") == "1":
		var renderers: Array = world.get("_wall_edge_renderers")
		for r: Variant in renderers:
			r.call("set_edge_walls_visible", false)
		floor_zero.walls_layer.visible = false
		floor_one.walls_layer.visible = false
	if OS.get_environment("CAPTURE_HIDE_ROOF") == "1":
		floor_zero.roof_layer.visible = false
		floor_one.roof_layer.visible = false

	var camera: Camera2D = get_viewport().get_camera_2d()
	if camera != null:
		camera.position_smoothing_enabled = false
		camera.set("look_ahead_strength", 0.0)
		camera.offset = Vector2.ZERO
		if OS.get_environment("CAPTURE_ZOOM") != "":
			var z: float = float(OS.get_environment("CAPTURE_ZOOM"))
			camera.set("_target_zoom", z)
			camera.zoom = Vector2(z, z)
	if OS.get_environment("CAPTURE_FALL") == "1":
		# Captura a mitad de la caída animada, no el resultado instantáneo.
		for _i in range(300):
			await get_tree().physics_frame
			if manager.is_falling() and player.get_visual_height_offset() >= 80.0:
				break
		print("[CaptureV3] fall h=%.1f falling=%s" % [
			player.get_visual_height_offset(), str(manager.is_falling())
		])
	else:
		var frames: int = int(OS.get_environment("CAPTURE_FRAMES")) if OS.get_environment("CAPTURE_FRAMES") != "" else 60
		for _i in range(frames):
			await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = OS.get_environment("CAPTURE_PATH")
	if path == "":
		path = "user://capture_v3.png"
	print("[CaptureV3] save=", path, " err=", img.save_png(path), " cell=", cell, " floor=", target_floor)
	print("[CaptureV3] mode=", world.call("get_wall_rendering_mode"), " f1_ground=", floor_one.ground_layer.visible, " f1_roof_a=%.2f" % floor_one.roof_layer.modulate.a, " f0_roof_a=%.2f" % floor_zero.roof_layer.modulate.a)
	get_tree().quit()
