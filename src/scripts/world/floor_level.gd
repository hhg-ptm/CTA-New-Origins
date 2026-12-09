class_name FloorLevel
extends Node2D
## Represents a single vertical building/world floor (Z-level).
##
## Isolates TileMapLayer collisions, Y-sorting, wall cutaway shader, and
## interactables per floor, while hiding floors above the player.

const FLOOR_HEIGHT_PX: float = IsoConfig.LEVEL_HEIGHT_PX

@export var floor_index: int = 0

var ground_layer: TileMapLayer
var y_sort_root: Node2D
var walls_layer: TileMapLayer
var roof_layer: TileMapLayer
var room_grid: RoomGrid
var edge_collision_mode: bool = false
var _is_active_floor: bool = false
## El cutaway solo debe recortar muros cuando el jugador está dentro de un
## edificio. Fuera de él las paredes se ven completas.
var _cutaway_enabled: bool = false
var room_grid_bounds: Rect2i = Rect2i()
## Al subir o bajar una rampa, las plantas implicadas se funden poco a poco.
## 1 = normal, 0 = invisible. Con `_climb_mask_enabled` el fundido se limita al
## rectángulo de la vivienda para no borrar la calle de la planta 0.
var _climb_reveal: float = 1.0
var _climb_mask_enabled: bool = false
var _climb_footprint: Rect2i = Rect2i()
var _floor_tint: Color = Color.WHITE

var _wall_shader_mat: ShaderMaterial
var _ground_shader_mat: ShaderMaterial
var _roof_shader_mat: ShaderMaterial
var _occlusion_mask_enabled: bool = false
var _occlusion_footprint: Rect2i = Rect2i()
## Alfa original del contenido interior que se oculta con el edificio.
var _occlusion_base_alpha: Dictionary = {}
## Celdas de suelo de la planta baja sustituidas por la calle mientras el
## edificio tapa al jugador (para no dejar un hueco negro).
var _occlusion_saved_ground: Dictionary = {}
var _macro_noise: FastNoiseLite
## Alfa original de cada mueble/puerta que participa en el fundido con máscara.
## Se restaura al terminar para no dejar objetos translúcidos.
var _masked_base_alpha: Dictionary = {}


func _init(p_floor_index: int = 0) -> void:
	floor_index = p_floor_index


func setup_layers(tileset: TileSet, cutaway_shader: Shader) -> void:
	StartupProfiler.mark("floor_%d_setup_start" % floor_index)
	name = "Floor_%d" % floor_index
	position.y = -float(floor_index) * FLOOR_HEIGHT_PX

	ground_layer = TileMapLayer.new()
	ground_layer.name = "GroundLayer"
	ground_layer.tile_set = tileset
	# Banda de z por planta: el suelo de la planta N queda por encima de los
	# muros/tejado de N-1, no debajo de ellos.
	ground_layer.z_index = floor_index * IsoConfig.FLOOR_Z_STRIDE - 1
	var macro_shader: Shader = load("res://shaders/ground_macro.gdshader") as Shader
	if macro_shader != null:
		_ground_shader_mat = ShaderMaterial.new()
		_ground_shader_mat.shader = macro_shader
		_macro_noise = FastNoiseLite.new()
		_macro_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
		_macro_noise.frequency = 0.02
		var noise_tex: NoiseTexture2D = NoiseTexture2D.new()
		noise_tex.noise = _macro_noise
		noise_tex.seamless = true
		noise_tex.width = 256
		noise_tex.height = 256
		_ground_shader_mat.set_shader_parameter("macro_noise", noise_tex)
		_ground_shader_mat.set_shader_parameter("macro_strength", 0.08 if VisualDebug.macro_enabled else 0.0)
		ground_layer.material = _ground_shader_mat
	add_child(ground_layer)

	y_sort_root = Node2D.new()
	y_sort_root.name = "YSortRoot"
	y_sort_root.y_sort_enabled = true
	y_sort_root.z_index = floor_index * IsoConfig.FLOOR_Z_STRIDE
	add_child(y_sort_root)

	walls_layer = TileMapLayer.new()
	walls_layer.name = "WallsLayer"
	walls_layer.tile_set = tileset
	walls_layer.y_sort_enabled = true
	if cutaway_shader != null:
		_wall_shader_mat = ShaderMaterial.new()
		_wall_shader_mat.shader = cutaway_shader
		walls_layer.material = _wall_shader_mat
	y_sort_root.add_child(walls_layer)

	roof_layer = TileMapLayer.new()
	roof_layer.name = "RoofLayer"
	roof_layer.tile_set = tileset
	# Los muros de esta planta usan z = WALL_Z_STEP dentro de la banda de la
	# planta. El tejado debe quedar por encima de ellos pero por debajo del
	# contenido de la planta siguiente: N*1000 + N*10 + 5.
	roof_layer.z_index = floor_index * IsoConfig.FLOOR_Z_STRIDE + floor_index * IsoConfig.WALL_Z_STEP + IsoConfig.ROOF_Z_OFFSET
	# El tejado es el techo de ESTA planta: se dibuja una altura de planta por
	# encima de su suelo, sobre la coronación de los muros (128x256). Si se deja
	# a y=0 queda a la altura del suelo y tapa la habitación de la misma planta.
	roof_layer.position.y = -FLOOR_HEIGHT_PX
	# Aplicar shader de cutaway al tejado para que también pueda fundirse
	# por oclusión (estilo PZ) y transición de escalera
	if cutaway_shader != null:
		var roof_mat: ShaderMaterial = ShaderMaterial.new()
		roof_mat.shader = cutaway_shader
		roof_layer.material = roof_mat
		_roof_shader_mat = roof_mat
	add_child(roof_layer)
	_apply_climb_shader_params()


func set_active_floor(active_floor: int) -> void:
	var is_current: bool = (floor_index == active_floor)
	_is_active_floor = is_current
	visible = true
	_floor_tint = Color.WHITE if is_current else Color(0.55, 0.58, 0.65, 1.0)
	_apply_floor_modulate()
	# La visibilidad de la planta la decide set_floor_hidden() desde FloorManager,
	# que conoce el edificio ocupado. El tejado no se oculta por índice de planta:
	# su opacidad la controla InteriorZone y debe seguir visible para otras casas.
	if roof_layer != null:
		roof_layer.visible = true

	if walls_layer != null:
		walls_layer.collision_enabled = is_current and not edge_collision_mode
	_sync_cutaway()
	if y_sort_root != null:
		for child: Node in y_sort_root.get_children():
			if child is Interactable:
				child.set_floor_active(is_current)
	StartupProfiler.mark("floor_%d_setup_done" % floor_index)


## Revela una planta completa (sin máscara) de forma progresiva: 0 = oculta,
## 1 = completamente visible. Se usa al documentar el fundido y como estado
## neutro; el tránsito real entre plantas usa `set_climb_transition`.
func set_climb_reveal(value: float) -> void:
	_climb_reveal = clampf(value, 0.0, 1.0)
	_climb_mask_enabled = false
	_climb_footprint = Rect2i()
	_apply_floor_modulate()
	_apply_climb_shader_params()


## Funde solo la parte de la planta que pertenece a la vivienda indicada. Así
## la calle y las casas vecinas de la planta 0 siguen visibles mientras la
## planta baja aparece o desaparece durante el tránsito por la escalera.
func set_climb_transition(value: float, footprint: Rect2i) -> void:
	_climb_reveal = clampf(value, 0.0, 1.0)
	_climb_footprint = footprint
	_climb_mask_enabled = footprint.size.x > 0 and footprint.size.y > 0
	_apply_floor_modulate()
	_apply_climb_shader_params()


func get_climb_reveal() -> float:
	return _climb_reveal


func is_climb_mask_enabled() -> bool:
	return _climb_mask_enabled


func get_climb_footprint() -> Rect2i:
	return _climb_footprint


func _apply_floor_modulate() -> void:
	var tint: Color = _floor_tint
	if ground_layer != null:
		# El alfa del suelo lo controla el shader (con o sin máscara).
		ground_layer.modulate = Color(tint.r, tint.g, tint.b, 1.0)
	if y_sort_root == null:
		return
	if _climb_mask_enabled:
		# El YSortRoot contiene al jugador, la escalera y también vecinos de la
		# calle. No se puede atenuar el nodo entero: se funde cada mueble/puerta
		# cuya celda cae dentro de la vivienda y se deja intacto el resto.
		y_sort_root.modulate = Color(tint.r, tint.g, tint.b, 1.0)
		_apply_masked_content_alpha(_climb_reveal)
	else:
		# Al salir del modo máscara se recuperan los alfas originales antes de
		# aplicar el fundido global (si lo hubiera).
		_restore_masked_content_alpha()
		y_sort_root.modulate = Color(tint.r, tint.g, tint.b, tint.a * _climb_reveal)


## Funde solo los objetos cuya base está dentro de la huella de la vivienda.
## El jugador y la escalera quedan fuera del fundido para que el tránsito sea
## legible; los muros usan el shader con la misma máscara.
func _apply_masked_content_alpha(alpha: float) -> void:
	var clamped: float = clampf(alpha, 0.0, 1.0)
	for child: Node in y_sort_root.get_children():
		if not _is_maskable_content(child):
			continue
		var item: CanvasItem = child as CanvasItem
		if item == null:
			continue
		var key: int = child.get_instance_id()
		if not _masked_base_alpha.has(key):
			_masked_base_alpha[key] = item.modulate.a
		item.modulate.a = float(_masked_base_alpha[key]) * clamped


func _restore_masked_content_alpha() -> void:
	if _masked_base_alpha.is_empty():
		return
	for child: Node in y_sort_root.get_children():
		var key: int = child.get_instance_id()
		if not _masked_base_alpha.has(key):
			continue
		var item: CanvasItem = child as CanvasItem
		if item != null:
			item.modulate.a = float(_masked_base_alpha[key])
	_masked_base_alpha.clear()


## ¿Es un objeto de interior que debe fundirse con la planta? Se excluyen el
## jugador, la escalera y las capas de muro (su alfa lo lleva el shader).
func _is_maskable_content(child: Node) -> bool:
	# La cámara cuelga de este YSortRoot para sobrevivir al cambio de planta;
	# no es contenido de la vivienda y no debe participar en el fundido.
	if child is PlayerController or child is StairsInteractable or child is Camera2D:
		return false
	if child.name == &"WallsLayer" or child.name == &"WallsN" or child.name == &"WallsW":
		return false
	var node2d: Node2D = child as Node2D
	if node2d == null or not (child is CanvasItem) or ground_layer == null:
		return false
	var cell: Vector2i = ground_layer.local_to_map(node2d.position)
	return _climb_footprint.has_point(cell)


func _apply_climb_shader_params() -> void:
	var mask_enabled: bool = _climb_mask_enabled and ground_layer != null
	var min_corner: Vector2 = Vector2(_climb_footprint.position)
	var max_corner: Vector2 = Vector2(_climb_footprint.end)
	var map_origin: Vector2 = Vector2.ZERO
	if ground_layer != null:
		map_origin = ground_layer.to_global(Vector2.ZERO)
	for mat_value: Variant in [_ground_shader_mat, _wall_shader_mat, _roof_shader_mat]:
		var mat: ShaderMaterial = mat_value as ShaderMaterial
		if mat == null:
			continue
		mat.set_shader_parameter("climb_reveal", _climb_reveal)
		mat.set_shader_parameter("climb_mask_enabled", mask_enabled)
		mat.set_shader_parameter("climb_min", min_corner)
		mat.set_shader_parameter("climb_max", max_corner)
		mat.set_shader_parameter("climb_map_origin", map_origin)
		mat.set_shader_parameter("climb_half_w", IsoConfig.HALF_W)
		mat.set_shader_parameter("climb_half_h", IsoConfig.HALF_H)
	_apply_occlusion_params()


## Activa o desactiva el recorte de muros. FloorManager lo llama según si el
## jugador está dentro del edificio ocupado; solo la planta activa lo aplica.
func set_cutaway_enabled(enabled: bool) -> void:
	_cutaway_enabled = enabled
	_sync_cutaway()


func is_cutaway_enabled() -> bool:
	return _cutaway_enabled


func _sync_cutaway() -> void:
	if _wall_shader_mat != null:
		_wall_shader_mat.set_shader_parameter("cutaway_enabled", _is_active_floor and _cutaway_enabled)


## Oculta el contenido de una planta concreta (suelo, paredes, muebles).
## El tejado no se oculta aquí: una misma capa puede contener tejados de varios
## edificios y cada InteriorZone funde solo el suyo.
func set_floor_hidden(hidden: bool) -> void:
	var shown: bool = not hidden
	if ground_layer != null:
		ground_layer.visible = shown
	if y_sort_root != null:
		y_sort_root.visible = shown


func set_edge_collision_mode(enabled: bool) -> void:
	edge_collision_mode = enabled
	if walls_layer != null:
		walls_layer.collision_enabled = _is_active_floor and not enabled
	if y_sort_root != null:
		for child: Node in y_sort_root.get_children():
			if child is Interactable and child.has_method("set_edge_collision_mode"):
				child.call("set_edge_collision_mode", enabled)


func update_player_cutaway(player_world_pos: Vector2, cutaway_radius: float = 280.0) -> void:
	if _wall_shader_mat != null:
		_wall_shader_mat.set_shader_parameter("player_world_pos", player_world_pos)
		_wall_shader_mat.set_shader_parameter("cutaway_radius", cutaway_radius)


## Oculta por completo el edificio cuya huella se indica cuando tapa al jugador
## desde fuera: muros, tejado, suelo interior y contenido. Sin fundido parcial:
## la casa desaparece entera y se ve al jugador y lo que hay detrás.
func set_occlusion_mask(enabled: bool, footprint: Rect2i = Rect2i()) -> void:
	var active: bool = enabled and footprint.size != Vector2i.ZERO
	if active == _occlusion_mask_enabled and footprint == _occlusion_footprint:
		return
	_restore_occlusion_ground()
	_restore_occlusion_content_alpha()
	_occlusion_mask_enabled = active
	_occlusion_footprint = footprint
	_apply_occlusion_params()
	if active:
		_fill_occlusion_ground()
		_apply_occlusion_content_alpha(0.0)


func is_occlusion_mask_enabled() -> bool:
	return _occlusion_mask_enabled


func _apply_occlusion_params() -> void:
	var active: bool = _occlusion_mask_enabled and _occlusion_footprint.size != Vector2i.ZERO
	var base_min: Vector2 = Vector2(_occlusion_footprint.position)
	var base_max: Vector2 = Vector2(_occlusion_footprint.end)
	for mat_value: Variant in [_wall_shader_mat, _roof_shader_mat, _ground_shader_mat]:
		var mat: ShaderMaterial = mat_value as ShaderMaterial
		if mat == null:
			continue
		var origin: Vector2 = Vector2.ZERO
		var min_corner: Vector2 = base_min
		var max_corner: Vector2 = base_max
		if mat == _ground_shader_mat:
			if ground_layer != null:
				# map_to_local((0,0)) incluye el desplazamiento de la rejilla
				# isométrica: sin él la máscara se desplaza una celda en X.
				origin = ground_layer.to_global(ground_layer.map_to_local(Vector2i.ZERO))
		elif mat == _roof_shader_mat and roof_layer != null:
			# El tejado se oculta en la huella ampliada una celda: el alero y el
			# desplazamiento de la textura sobresalen del rombo lógico.
			min_corner -= Vector2.ONE
			max_corner += Vector2.ONE
			origin = roof_layer.to_global(roof_layer.map_to_local(Vector2i.ZERO))
		else:
			# Las piezas de muro anclan a media celda fuera de la huella: se
			# amplía una celda para no dejar restos visibles.
			min_corner -= Vector2.ONE
			max_corner += Vector2.ONE
			if walls_layer != null:
				origin = walls_layer.to_global(walls_layer.map_to_local(Vector2i.ZERO))
		mat.set_shader_parameter("occlusion_mask_enabled", active and not (mat == _ground_shader_mat and floor_index == 0))
		mat.set_shader_parameter("occlusion_visible", 0.0 if active else 1.0)
		mat.set_shader_parameter("occlusion_mask_min", min_corner)
		mat.set_shader_parameter("occlusion_mask_max", max_corner)
		mat.set_shader_parameter("occlusion_mask_origin", origin)
		mat.set_shader_parameter("occlusion_mask_half_w", IsoConfig.HALF_W)
		mat.set_shader_parameter("occlusion_mask_half_h", IsoConfig.HALF_H)


## Sustituye el suelo interior de la planta baja por el material de la calle
## contigua, para que al desaparecer el edificio se vea el suelo real y no un
## hueco negro. En plantas superiores el suelo se oculta con el shader.
func _fill_occlusion_ground() -> void:
	if floor_index != 0 or ground_layer == null or _occlusion_footprint.size == Vector2i.ZERO:
		return
	if not _occlusion_saved_ground.is_empty():
		return
	var rect: Rect2i = _occlusion_footprint
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var cell: Vector2i = Vector2i(x, y)
			var donor: Array = _ground_donor(cell, rect)
			if donor.is_empty():
				continue
			_occlusion_saved_ground[cell] = [
				ground_layer.get_cell_source_id(cell),
				ground_layer.get_cell_atlas_coords(cell),
				ground_layer.get_cell_alternative_tile(cell),
			]
			ground_layer.set_cell(cell, int(donor[0]), donor[1], int(donor[2]))


## Busca una celda de suelo fuera de la huella, empezando por el norte, para
## reutilizar el material de la calle (asfalto, acera o hierba) del entorno.
func _ground_donor(cell: Vector2i, rect: Rect2i) -> Array:
	var candidates: Array[Vector2i] = [
		Vector2i(cell.x, rect.position.y - 1),
		Vector2i(rect.position.x - 1, cell.y),
		Vector2i(rect.end.x, cell.y),
		Vector2i(cell.x, rect.end.y),
	]
	for candidate: Vector2i in candidates:
		if rect.has_point(candidate):
			continue
		var source_id: int = ground_layer.get_cell_source_id(candidate)
		if source_id == -1:
			continue
		return [
			source_id,
			ground_layer.get_cell_atlas_coords(candidate),
			ground_layer.get_cell_alternative_tile(candidate),
		]
	return []


func _restore_occlusion_ground() -> void:
	if _occlusion_saved_ground.is_empty() or ground_layer == null:
		return
	for cell: Vector2i in _occlusion_saved_ground.keys():
		var saved: Array = _occlusion_saved_ground[cell]
		if int(saved[0]) == -1:
			ground_layer.erase_cell(cell)
		else:
			ground_layer.set_cell(cell, int(saved[0]), saved[1], int(saved[2]))
	_occlusion_saved_ground.clear()


## Oculta el mobiliario, puertas y ventanas cuya base cae dentro de la huella.
func _apply_occlusion_content_alpha(alpha: float) -> void:
	var clamped: float = clampf(alpha, 0.0, 1.0)
	for child: Node in y_sort_root.get_children():
		if not _is_occludable_content(child):
			continue
		var item: CanvasItem = child as CanvasItem
		if item == null:
			continue
		var key: int = child.get_instance_id()
		if not _occlusion_base_alpha.has(key):
			_occlusion_base_alpha[key] = item.modulate.a
		item.modulate.a = float(_occlusion_base_alpha[key]) * clamped


func _restore_occlusion_content_alpha() -> void:
	if _occlusion_base_alpha.is_empty():
		return
	for child: Node in y_sort_root.get_children():
		var key: int = child.get_instance_id()
		if not _occlusion_base_alpha.has(key):
			continue
		var item: CanvasItem = child as CanvasItem
		if item != null:
			item.modulate.a = float(_occlusion_base_alpha[key])
	_occlusion_base_alpha.clear()


func _is_occludable_content(child: Node) -> bool:
	if child is PlayerController or child is Camera2D:
		return false
	if child.name == &"WallsLayer" or child.name == &"WallsN" or child.name == &"WallsW":
		return false
	var node2d: Node2D = child as Node2D
	if node2d == null or not (child is CanvasItem) or ground_layer == null:
		return false
	var cell: Vector2i = ground_layer.local_to_map(node2d.position)
	return _occlusion_footprint.has_point(cell)


func rebuild_room_grid(edge_grid: EdgeGrid, bounds: Rect2i = Rect2i()) -> void:
	if ground_layer == null:
		return
	StartupProfiler.mark("room_grid_floor_%d_start" % floor_index)
	room_grid_bounds = bounds if bounds.size != Vector2i.ZERO else ground_layer.get_used_rect().grow(2)
	room_grid = RoomGrid.new()
	room_grid.compute_from_edge_grid(edge_grid, room_grid_bounds, floor_index)
	StartupProfiler.mark("room_grid_floor_%d_ready" % floor_index)


func is_interior_world_pos(world_pos: Vector2) -> bool:
	if room_grid == null or ground_layer == null:
		return false
	var local_cell: Vector2i = ground_layer.local_to_map(ground_layer.to_local(world_pos))
	return room_grid.is_interior_world_cell(local_cell)


func get_wall_cutaway_material() -> ShaderMaterial:
	return _wall_shader_mat


func set_macro_enabled(enabled: bool) -> void:
	if ground_layer == null:
		return
	if _ground_shader_mat == null:
		var macro_shader: Shader = load("res://shaders/ground_macro.gdshader") as Shader
		if macro_shader == null:
			return
		_ground_shader_mat = ShaderMaterial.new()
		_ground_shader_mat.shader = macro_shader
		_macro_noise = FastNoiseLite.new()
		_macro_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
		_macro_noise.frequency = 0.02
		var noise_tex: NoiseTexture2D = NoiseTexture2D.new()
		noise_tex.noise = _macro_noise
		noise_tex.seamless = true
		noise_tex.width = 256
		noise_tex.height = 256
		_ground_shader_mat.set_shader_parameter("macro_noise", noise_tex)
		ground_layer.material = _ground_shader_mat
	_ground_shader_mat.set_shader_parameter("macro_strength", 0.08 if enabled else 0.0)
	_apply_climb_shader_params()
