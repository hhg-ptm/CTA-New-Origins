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
	await _shot("behind_north", Vector2i(3, -6))
	var camera: Camera2D = _player.get("_camera") as Camera2D
	if camera != null:
		camera.set("_target_zoom", 2.0)
		await get_tree().create_timer(1.0).timeout
		await _shot("behind_north_zoom2", Vector2i(3, -6))
		camera.set("_target_zoom", 0.5)
		await get_tree().create_timer(1.0).timeout
		await _shot("behind_north_zoom05", Vector2i(3, -6))
		camera.set("_target_zoom", 1.0)
		await get_tree().create_timer(1.0).timeout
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
	var wall_hole: Variant = null
	var wall_strength: Variant = null
	var roof_hole: Variant = null
	var ground_hole: Variant = null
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
		wall_hole = wall_mat.get_shader_parameter("occlusion_hole_enabled")
		wall_strength = wall_mat.get_shader_parameter("occlusion_hole_strength")
	if roof_mat != null:
		roof_hole = roof_mat.get_shader_parameter("occlusion_hole_enabled")
	if ground_mat != null:
		ground_hole = ground_mat.get_shader_parameter("occlusion_hole_enabled")
	print("[OcclusionProbe] %s cell=%s zones=%s roof_a=%.2f hole(wall=%s roof=%s upper_ground=%s strength=%.2f)" % [
		label, str(cell), str(report), roof_alpha, str(wall_hole), str(roof_hole),
		str(ground_hole), float(wall_strength) if wall_strength != null else -1.0,
	])
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png("user://occlusion_%s.png" % label)
