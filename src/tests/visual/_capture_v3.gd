extends Node2D
## Captura reproducible para las puertas visuales (V3+). No forma parte del
## juego: instancia el mundo de prueba, coloca al jugador en una celda, elige
## planta y guarda un PNG. Variables de entorno:
##   CAPTURE_PATH, CAPTURE_CELL="x,y", CAPTURE_FLOOR, CAPTURE_ZOOM,
##   CAPTURE_FRAMES, CAPTURE_LEGACY=1, CAPTURE_HIDE_ROOF=1, CAPTURE_NO_WALLS=1,
##   CAPTURE_HOUR=0..23, CAPTURE_MAIN=1, CAPTURE_NO_PERCEPTION=1,
##   CAPTURE_RAMP_ENTRY="x,y", CAPTURE_RAMP_PROGRESS=0..1,
##   CAPTURE_REVEAL=0..1, CAPTURE_REVEAL_FLOOR=0|1

const WORLD_SCENE: PackedScene = preload("res://scenes/world/test_world.tscn")
const MAIN_SCENE: PackedScene = preload("res://scenes/main/main.tscn")


func _ready() -> void:
	var world: Node2D
	if OS.get_environment("CAPTURE_MAIN") == "1":
		# Captura la escena de juego real (main.tscn), con HUD, para demostrar
		# que el sistema está conectado fuera del mundo de pruebas.
		var main: Node2D = MAIN_SCENE.instantiate() as Node2D
		add_child(main)
		world = main.get_node_or_null("TestWorld") as Node2D
	else:
		world = WORLD_SCENE.instantiate() as Node2D
		add_child(world)
	if world == null:
		push_error("[CaptureV3] no se encontró TestWorld")
		get_tree().quit(1)
		return
	for _i in range(900):
		if world.has_method("get_player") and world.get_player() != null:
			break
		await get_tree().process_frame
	var player: PlayerController = world.get_player() as PlayerController
	var floor_zero: FloorLevel = world.get("_floor_0") as FloorLevel
	var floor_one: FloorLevel = world.get("_floor_1") as FloorLevel
	# Hora determinista para comparar día y noche con la misma cámara.
	var hour_env: String = OS.get_environment("CAPTURE_HOUR")
	if hour_env != "":
		GameTime.hour = clampi(int(hour_env), 0, 23)
		GameTime.minute = 0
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

	# Dirección de mirada determinista para capturar el cono de visión.
	var look_dir: Vector2 = Vector2.ZERO
	var look_env: String = OS.get_environment("CAPTURE_LOOK")
	if look_env != "":
		var look_parts: PackedStringArray = look_env.split(",")
		if look_parts.size() == 2:
			look_dir = Vector2(float(look_parts[0]), float(look_parts[1]))
			player.aim_override = look_dir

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
	# Inspección de geometría: apaga el velo de percepción para ver la escalera
	# tal cual, sin el cono de visión oscureciendo el resto de la escena.
	if OS.get_environment("CAPTURE_NO_PERCEPTION") == "1":
		var perception_off: PerceptionSystem = world.get_node_or_null("Perception") as PerceptionSystem
		if perception_off != null:
			perception_off.visible = false

	var stairs_up: StairsInteractable = floor_zero.y_sort_root.get_node_or_null("StairsUp") as StairsInteractable
	# Posición exacta dentro del tramo para documentar la revelación gradual.
	var stairs_down: StairsInteractable = floor_one.y_sort_root.get_node_or_null("StairsDown") as StairsInteractable
	var ramp_progress_env: String = OS.get_environment("CAPTURE_RAMP_PROGRESS")
	if ramp_progress_env != "" and ramp_entry != "":
		var ramp_stairs: StairsInteractable = stairs_up if target_floor == 0 else stairs_down
		if ramp_stairs != null:
			var t: float = clampf(float(ramp_progress_env), 0.0, 0.95)
			var entry_cell := Vector2i(2, -2) if target_floor == 0 else Vector2i(2, -4)
			var entry_pos: Vector2 = floor_ref.ground_layer.to_global(
				floor_ref.ground_layer.map_to_local(entry_cell)
			)
			player.global_position = entry_pos + ramp_stairs.exit_offset * t
			player.velocity = Vector2.ZERO
			for _i in range(6):
				await get_tree().physics_frame
	# Aísla el fundido de una planta: misma cámara y mismo punto del tramo,
	# cambiando solo el alfa. Con CAPTURE_REVEAL_FLOOR=0 se documenta también
	# la planta baja, limitada a la vivienda.
	var reveal_env: String = OS.get_environment("CAPTURE_REVEAL")
	if reveal_env != "":
		manager.set_process(false)
		var reveal_value: float = clampf(float(reveal_env), 0.0, 1.0)
		var reveal_floor: int = int(OS.get_environment("CAPTURE_REVEAL_FLOOR")) if OS.get_environment("CAPTURE_REVEAL_FLOOR") != "" else 1
		if reveal_floor == 0:
			var house_zone: InteriorZone = floor_zero.get_node_or_null("HouseGroundZone") as InteriorZone
			var footprint: Rect2i = house_zone.footprint if house_zone != null else Rect2i()
			floor_zero.set_floor_hidden(false)
			floor_zero.set_climb_transition(reveal_value, footprint)
		else:
			floor_one.set_floor_hidden(false)
			floor_one.set_climb_reveal(reveal_value)
		for _i in range(4):
			await get_tree().process_frame
	if stairs_up != null:
		print("[CaptureV3] stairs polys=%d visual_h=%.1f progress=%.2f h=%.1f reveal=%.2f" % [
			stairs_up.get_visual_polygon_count(), stairs_up.get_visual_height_px(),
			stairs_up.get_progress(), player.get_visual_height_offset(),
			floor_one.get_climb_reveal()
		])
	if stairs_down != null and stairs_down.get_visual_root() != null:
		var vr: Node2D = stairs_down.get_visual_root()
		print("[CaptureV3] down polys=%d z=%d root_z=%d pos=%s visible=%s" % [
			stairs_down.get_visual_polygon_count(), vr.z_index,
			floor_one.y_sort_root.z_index, str(vr.global_position), str(vr.visible)
		])
	var perception_cap: PerceptionSystem = world.get_node_or_null("Perception") as PerceptionSystem
	var day_night_cap: CanvasModulate = world.get_node_or_null("DayNightCycle") as CanvasModulate
	if day_night_cap != null:
		day_night_cap.call("_update_color")
		print("[CaptureV3] hour=%d progress=%.3f processing=%s color=%s" % [
			GameTime.hour, GameTime.get_day_progress(), str(day_night_cap.is_processing()),
			str(day_night_cap.color)
		])
	if perception_cap != null:
		perception_cap.refresh_ambient_darkness()
		print("[CaptureV3] darkness=%.3f day=%.2f night=%.2f f0_reveal=%.2f f0_mask=%s f1_reveal=%.2f" % [
			perception_cap.get_effective_darkness(), perception_cap.day_darkness,
			perception_cap.night_darkness, floor_zero.get_climb_reveal(),
			str(floor_zero.is_climb_mask_enabled()), floor_one.get_climb_reveal()
		])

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
	elif OS.get_environment("CAPTURE_MEMORY_STAGE") != "":
		# "visible": mira al objetivo; "remembered": aparta la vista y captura
		# antes de que la memoria se apague; "faded": espera al desvanecido.
		var perception: PerceptionSystem = world.get_node_or_null("Perception") as PerceptionSystem
		var stage: String = OS.get_environment("CAPTURE_MEMORY_STAGE")
		var target_world: Vector2 = player.global_position + look_dir.normalized() * 120.0
		for _i in range(40):
			await get_tree().process_frame
		if perception != null:
			perception.force_update()
		if stage == "remembered" or stage == "faded":
			player.aim_override = -look_dir
			var wait: float = 0.5
			if perception != null:
				wait = perception.memory_hold_seconds * 0.4 if stage == "remembered" else perception.memory_hold_seconds + perception.memory_fade_seconds + 0.3
			await get_tree().create_timer(wait).timeout
			if perception != null:
				perception.force_update()
		if perception != null:
			print("[CaptureV3] perception stage=%s visible_cells=%d target=%.3f grid=%s" % [
				stage, perception.get_visible_cell_count(),
				perception.get_visibility_at_world(target_world),
				str(perception.get_grid_size())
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
	var cam_now: Camera2D = get_viewport().get_camera_2d()
	print("[CaptureV3] player_pos=%s cam_pos=%s cam_parent=%s" % [
		str(player.global_position), str(cam_now.global_position if cam_now != null else Vector2.ZERO),
		str(cam_now.get_parent().name if cam_now != null and cam_now.get_parent() != null else "<none>")
	])
	print("[CaptureV3] mode=", world.call("get_wall_rendering_mode"), " active=", manager.get_active_floor_index(), " player_floor=", player.current_floor, " f1_ground=", floor_one.ground_layer.visible, " f1_ysort=", floor_one.y_sort_root.visible, " f1_roof_a=%.2f" % floor_one.roof_layer.modulate.a, " f0_roof_a=%.2f" % floor_zero.roof_layer.modulate.a)
	get_tree().quit()
