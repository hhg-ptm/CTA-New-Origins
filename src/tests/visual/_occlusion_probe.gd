extends Node2D
## Sonda visual de oclusión: coloca al jugador cerca/detrás de la casa y del bar
## para comprobar si el edificio lo tapa y qué partes se ocultan. D17: desde la
## calle la casa se ve cerrada; el interior no debe verse en ningún caso.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/main.tscn")

var _world: Node
var _player: PlayerController
var _floor_zero: FloorLevel
var _perception: PerceptionSystem


func _ready() -> void:
	var main: Node2D = MAIN_SCENE.instantiate() as Node2D
	add_child(main)
	_world = main.get_node_or_null("TestWorld")
	if _world == null:
		push_error("[OcclusionProbe] no se encontró TestWorld")
		get_tree().quit(1)
		return
	for _i in range(900):
		if _world.has_method("get_player") and _world.get_player() != null:
			break
		await get_tree().process_frame
	_player = _world.get_player() as PlayerController
	_floor_zero = _world.get("_floor_0") as FloorLevel
	_perception = _world.get_node_or_null("Perception") as PerceptionSystem
	if _player == null or _floor_zero == null:
		push_error("[OcclusionProbe] jugador o planta no disponible")
		get_tree().quit(1)
		return

	_player.set_physics_process(false)
	await get_tree().create_timer(0.5).timeout
	await _shot("front", Vector2i(3, 0))
	await _measure_fps("front", 2.0)
	await _shot("street_east", Vector2i(7, -3))
	await _shot("behind_north", Vector2i(3, -6))
	await _measure_fps("behind_north", 2.0)
	await _shot("behind_west", Vector2i(-1, -3))
	await _shot("behind_ne", Vector2i(8, -6))
	await _shot("deep_north", Vector2i(0, -10))
	await _shot("deep_mid", Vector2i(3, -8))
	await _shot("deep_far", Vector2i(3, -9))
	await _shot("far", Vector2i(0, 6))
	await _shot("bar_street", Vector2i(-6, -2))
	await _shot("bar_behind", Vector2i(-11, -8))
	await _shot("inside", Vector2i(3, -3))
	get_tree().quit()


func _shot(label: String, cell: Vector2i) -> void:
	_player.global_position = _floor_zero.ground_layer.to_global(
		_floor_zero.ground_layer.map_to_local(cell)
	)
	_player.velocity = Vector2.ZERO
	for _i in range(20):
		await get_tree().process_frame
	# La cámara tiene suavizado: tras un teletransporte hay que forzar el
	# encuadre o la captura sale a medio camino y el jugador no queda centrado.
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam != null:
		cam.reset_smoothing()
	await get_tree().create_timer(0.35).timeout

	if _perception != null:
		_perception.force_update()

	var zones: Array = get_tree().get_nodes_in_group(&"interior_zones")
	var report: Array[String] = []
	for node: Node in zones:
		var zone: InteriorZone = node as InteriorZone
		if zone == null or zone.floor_index != 0:
			continue
		report.append("%s occ=%s hit=%s" % [
			zone.name, str(zone.is_occupied()), str(zone.is_occluding_player(_player)),
		])
	var floor_one: FloorLevel = _world.get("_floor_1") as FloorLevel
	var roof_alpha: float = 1.0
	var wall_slice: Variant = null
	var wall_height_mode: Variant = null
	var wall_keep: Variant = null
	var roof_mask: Variant = null
	var roof_visible: Variant = null
	var roof_mat: ShaderMaterial = null
	if floor_one != null and floor_one.roof_layer != null:
		roof_alpha = floor_one.roof_layer.modulate.a
		roof_mat = floor_one.roof_layer.material as ShaderMaterial
	var wall_mat: ShaderMaterial = _floor_zero.get_wall_cutaway_material()
	if wall_mat != null:
		wall_slice = wall_mat.get_shader_parameter("slice_enabled")
		wall_height_mode = wall_mat.get_shader_parameter("slice_height_mode")
		wall_keep = wall_mat.get_shader_parameter("slice_keep_frac")
	if roof_mat != null:
		roof_mask = roof_mat.get_shader_parameter("occlusion_mask_enabled")
		roof_visible = roof_mat.get_shader_parameter("occlusion_visible")
	var upper_visible: bool = floor_one != null and floor_one.ground_layer != null and floor_one.ground_layer.visible
	var upper_ysort: bool = floor_one != null and floor_one.y_sort_root != null and floor_one.y_sort_root.visible
	var actual_cell: Vector2i = _floor_zero.ground_layer.local_to_map(
		_floor_zero.ground_layer.to_local(_player.global_position)
	)
	var interior_vis: float = _perception.get_cell_visibility(Vector2i(3, -3)) if _perception != null else -1.0
	var bar_interior_vis: float = _perception.get_cell_visibility(Vector2i(-9, -3)) if _perception != null else -1.0
	var cam_node: Camera2D = get_viewport().get_camera_2d()
	var screen_pos: Vector2 = get_viewport().get_canvas_transform() * _player.global_position
	var cam_center: Vector2 = cam_node.get_screen_center_position() if cam_node != null else Vector2.ZERO
	var manager: FloorManager = _world.get("_floor_manager") as FloorManager
	var occlusion_from: int = manager.get_occlusion_from() if manager != null else -99
	print("[OcclusionProbe] %s cell=%s actual=%s pos=%s screen=%s cam_center=%s zones=%s vis(house)=%.2f vis(bar)=%.2f roof_a=%.2f slice(wall=%s height_mode=%s keep=%s) roof_mask=%s/%s slab=%s upper_ysort=%s from=%d" % [
		label, str(cell), str(actual_cell), str(_player.global_position), str(screen_pos), str(cam_center),
		str(report), interior_vis, bar_interior_vis, roof_alpha, str(wall_slice), str(wall_height_mode), str(wall_keep),
		str(roof_mask), str(roof_visible), str(upper_visible), str(upper_ysort), occlusion_from,
	])
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png("user://occlusion_%s.png" % label)


func _measure_fps(label: String, seconds: float) -> void:
	await get_tree().create_timer(0.5).timeout
	var frames: int = 0
	var start_ms: int = Time.get_ticks_msec()
	var duration_ms: int = int(seconds * 1000.0)
	while Time.get_ticks_msec() - start_ms < duration_ms:
		await get_tree().process_frame
		frames += 1
	var elapsed: float = maxf(float(Time.get_ticks_msec() - start_ms) / 1000.0, 0.001)
	print("[OcclusionProbe] fps %s = %.1f (frames=%d, %.2fs)" % [
		label, float(frames) / elapsed, frames, elapsed,
	])

