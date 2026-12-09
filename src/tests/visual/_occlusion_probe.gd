extends Node2D
## Sonda visual de oclusión: coloca al jugador detrás de la casa y del bar para
## comprobar si el edificio lo tapa y qué partes se funden.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/main.tscn")

var _world: Node
var _player: PlayerController
var _floor_zero: FloorLevel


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
	if _player == null or _floor_zero == null:
		push_error("[OcclusionProbe] jugador o planta no disponible")
		get_tree().quit(1)
		return

	_player.set_physics_process(false)
	await get_tree().create_timer(0.5).timeout
	await _shot("front", Vector2i(3, 0))
	await _measure_fps("front", 2.0)
	await _shot("behind_north", Vector2i(3, -6))
	await _measure_fps("behind_north", 2.0)
	await _shot("behind_west", Vector2i(-1, -3))
	await _shot("behind_ne", Vector2i(8, -6))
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
	await get_tree().create_timer(0.35).timeout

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
	var wall_mask: Variant = null
	var wall_visible: Variant = null
	var roof_mask: Variant = null
	var roof_visible: Variant = null
	var ground_mask: Variant = null
	var ground_visible: Variant = null
	var ground_origin: Variant = null
	var ground_min: Variant = null
	var ground_max: Variant = null
	var mat: ShaderMaterial = null
	var roof_mat: ShaderMaterial = null
	var ground_mat: ShaderMaterial = null
	if floor_one != null and floor_one.roof_layer != null:
		roof_alpha = floor_one.roof_layer.modulate.a
		roof_mat = floor_one.roof_layer.material as ShaderMaterial
	if floor_one != null and floor_one.ground_layer != null:
		ground_mat = floor_one.ground_layer.material as ShaderMaterial
	var wall_mat: ShaderMaterial = _floor_zero.get_wall_cutaway_material()
	if wall_mat != null:
		wall_mask = wall_mat.get_shader_parameter("occlusion_mask_enabled")
		wall_visible = wall_mat.get_shader_parameter("occlusion_visible")
	if roof_mat != null:
		roof_mask = roof_mat.get_shader_parameter("occlusion_mask_enabled")
		roof_visible = roof_mat.get_shader_parameter("occlusion_visible")
	if ground_mat != null:
		ground_mask = ground_mat.get_shader_parameter("occlusion_mask_enabled")
		ground_visible = ground_mat.get_shader_parameter("occlusion_visible")
		ground_origin = ground_mat.get_shader_parameter("occlusion_mask_origin")
		ground_min = ground_mat.get_shader_parameter("occlusion_mask_min")
		ground_max = ground_mat.get_shader_parameter("occlusion_mask_max")
	print("[OcclusionProbe] %s cell=%s zones=%s roof_a=%.2f mask(wall=%s/%s roof=%s/%s upper_ground=%s/%s) ground_origin=%s min=%s max=%s" % [
		label, str(cell), str(report), roof_alpha, str(wall_mask), str(wall_visible),
		str(roof_mask), str(roof_visible), str(ground_mask), str(ground_visible), str(ground_origin),
		str(ground_min), str(ground_max),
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
