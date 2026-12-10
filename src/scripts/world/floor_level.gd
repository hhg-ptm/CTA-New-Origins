class_name FloorLevel
extends Node2D
## Represents a single vertical building/world floor (Z-level).
##
## Isolates TileMapLayer collisions, Y-sorting, wall cutaway shader, and
## interactables per floor, while hiding floors above the player.

const FLOOR_HEIGHT_PX: float = IsoConfig.LEVEL_HEIGHT_PX
## Fracción inferior de la textura de muro que se conserva al cortar el edificio
## oclusor. 0.25 ≈ 1 m de zócalo: deja ver el suelo, los muebles y al jugador,
## pero el edificio sigue cerrado por las cuatro caras.
const WALL_CUT_KEEP_FRACTION: float = 0.25
## Alfa mínimo del muro delantero en el cutaway interior. Debe coincidir con el
## uniform `near_alpha` de `wall_cutaway.gdshader` (0.14).
const CUTAWAY_NEAR_ALPHA: float = 0.14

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
## Material propio de las piezas de arista. Comparte shader con el legacy, pero
## usa el corte por altura (UV) en vez de la línea de pantalla del TileMapLayer.
var _edge_wall_shader_mat: ShaderMaterial
var _ground_shader_mat: ShaderMaterial
var _roof_shader_mat: ShaderMaterial
var _occlusion_mask_enabled: bool = false
var _occlusion_footprint: Rect2i = Rect2i()
## Línea horizontal (y de mundo) del modo legacy: por encima de ella se ocultan
## los muros del TileMapLayer. Las aristas usan corte por altura (UV).
var _slice_cut_y: float = -100000.0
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
		_edge_wall_shader_mat = _wall_shader_mat.duplicate() as ShaderMaterial
		_edge_wall_shader_mat.set_shader_parameter("slice_height_mode", true)
		_edge_wall_shader_mat.set_shader_parameter("slice_keep_frac", WALL_CUT_KEEP_FRACTION)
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
	for mat_value: Variant in [_ground_shader_mat, _wall_shader_mat, _edge_wall_shader_mat, _roof_shader_mat]:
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
	var active: bool = _is_active_floor and _cutaway_enabled
	_set_wall_shader_param("cutaway_enabled", active)
	# Al apagarse (salir de la casa o cambiar de planta) los sprites recuperan
	# su opacidad aunque esta planta deje de recibir `update_player_cutaway`.
	if not active:
		_reset_interactable_cutaway()


func _reset_interactable_cutaway() -> void:
	if y_sort_root == null:
		return
	for child: Node in y_sort_root.get_children():
		if child.has_method("set_cutaway_fade"):
			child.call("set_cutaway_fade", 1.0)


## Oculta el contenido de una planta concreta (suelo, paredes, muebles).
## El tejado no se oculta aquí: una misma capa puede contener tejados de varios
## edificios y cada InteriorZone funde solo el suyo.
func set_floor_hidden(hidden: bool) -> void:
	var shown: bool = not hidden
	if ground_layer != null:
		ground_layer.visible = shown
	if y_sort_root != null:
		y_sort_root.visible = shown


## Baja el tejado de esta planta hasta la coronación de la planta de abajo:
## `position.y = 0` lo deja justo encima del suelo de esta planta, es decir, en
## el techo del piso inferior. Se usa desde fuera (D17) para que, al desaparecer
## solo la parte de arriba, el edificio quede cerrado con un tejado de verdad en
## lugar de enseñar la losa y el hueco de la escalera.
func set_roof_cap(enabled: bool) -> void:
	if roof_layer == null:
		return
	var target_y: float = 0.0 if enabled else -FLOOR_HEIGHT_PX
	if is_equal_approx(roof_layer.position.y, target_y):
		return
	roof_layer.position.y = target_y
	_apply_occlusion_params()


func set_edge_collision_mode(enabled: bool) -> void:
	edge_collision_mode = enabled
	if walls_layer != null:
		walls_layer.collision_enabled = _is_active_floor and not enabled
	if y_sort_root != null:
		for child: Node in y_sort_root.get_children():
			if child is Interactable and child.has_method("set_edge_collision_mode"):
				child.call("set_edge_collision_mode", enabled)


func update_player_cutaway(player_world_pos: Vector2, cutaway_radius: float = 280.0) -> void:
	_set_wall_shader_param("player_world_pos", player_world_pos)
	_set_wall_shader_param("cutaway_radius", cutaway_radius)
	_apply_interactable_cutaway_alpha(player_world_pos, cutaway_radius)


## Puertas y ventanas son sprites independientes del muro. Para que no queden
## opacas cuando el cutaway interior funde su pared, se les aplica la misma
## curva que al shader: cerca del jugador y por delante, alfa `near_alpha`;
## fuera del radio o detrás, opacas.
func _apply_interactable_cutaway_alpha(player_world_pos: Vector2, cutaway_radius: float) -> void:
	if y_sort_root == null:
		return
	var active: bool = _is_active_floor and _cutaway_enabled
	for child: Node in y_sort_root.get_children():
		if not child.has_method("set_cutaway_fade"):
			continue
		var alpha: float = 1.0
		var node2d: Node2D = child as Node2D
		if active and node2d != null:
			# Se usa la base de la pieza de muro, no el centro de la celda: así
			# el sprite se funde exactamente igual que la pared que tiene detrás.
			var pos: Vector2 = _wall_piece_base_for(node2d)
			var dy: float = pos.y - player_world_pos.y
			# Mismo umbral que las piezas de arista: solo lo que queda delante.
			if dy > -20.0:
				var dist: float = Vector2((pos.x - player_world_pos.x) * 0.78, dy).length()
				if dist < cutaway_radius:
					alpha = lerpf(CUTAWAY_NEAR_ALPHA, 1.0, smoothstep(48.0, cutaway_radius, dist))
		child.call("set_cutaway_fade", alpha)


## Base de la pieza de arista que dibuja el muro de un interactable. Las caras
## N/W se anclan a media celda respecto al centro; las S/E, a la celda vecina.
func _wall_piece_base_for(node: Node2D) -> Vector2:
	var offset: Vector2 = Vector2(IsoConfig.HALF_W * 0.5, -IsoConfig.HALF_H * 0.5)
	if node is Interactable:
		match (node as Interactable).wall_side:
			Interactable.WallSide.SOUTH:
				offset = Vector2(-IsoConfig.HALF_W * 0.5, IsoConfig.HALF_H * 0.5)
			Interactable.WallSide.EAST:
				offset = Vector2(IsoConfig.HALF_W * 0.5, IsoConfig.HALF_H * 0.5)
			Interactable.WallSide.WEST:
				offset = Vector2(-IsoConfig.HALF_W * 0.5, -IsoConfig.HALF_H * 0.5)
	return node.global_position + offset


## Cutaway estilo Project Zomboid cuando el jugador queda detrás del edificio:
## se oculta solo el tejado (entero, sobre su huella) y se corta la parte alta
## de los muros con un plano horizontal (25 % inferior visible). El suelo, el
## mobiliario y el zócalo se conservan: la casa sigue viéndose como casa
## mientras el jugador aparece. `cut_y` solo lo usa el modo legacy (TileMapLayer).
func set_occlusion_mask(enabled: bool, footprint: Rect2i = Rect2i(), cut_y: float = -100000.0) -> void:
	var active: bool = enabled and footprint.size != Vector2i.ZERO
	if cut_y > -99999.0:
		_slice_cut_y = cut_y
	if active == _occlusion_mask_enabled and footprint == _occlusion_footprint:
		return
	_occlusion_mask_enabled = active
	_occlusion_footprint = footprint
	_apply_occlusion_params()


## Altura del sprite del jugador por encima de sus pies y semi-ancho, medidos
## sobre el sprite dibujado (ver `player.gd`, que usa 110 px de pies a cabeza).
const PLAYER_SPRITE_HEAD_PX: float = 110.0
const PLAYER_SPRITE_HALF_WIDTH_PX: float = 26.0


## ¿Alguna pieza de muro de ESTA planta y ESTE edificio se dibuja por delante
## del jugador y se cruza con su sprite? Permite ocultar solo las plantas que de
## verdad lo tapan: la trasera de la planta baja no cuenta si el jugador está
## por encima de ella, porque el Y-sort la dibuja detrás de él.
func wall_covers_player(player: PlayerController, footprint: Rect2i) -> bool:
	if player == null or y_sort_root == null or footprint.size == Vector2i.ZERO:
		return false
	var feet: Vector2 = player.global_position
	var sprite_rect := Rect2(
		Vector2(feet.x - PLAYER_SPRITE_HALF_WIDTH_PX, feet.y - PLAYER_SPRITE_HEAD_PX),
		Vector2(PLAYER_SPRITE_HALF_WIDTH_PX * 2.0, PLAYER_SPRITE_HEAD_PX)
	)
	var padded: Rect2i = footprint.grow(1)
	for layer_name: StringName in [&"WallsN", &"WallsW"]:
		var layer: Node2D = y_sort_root.get_node_or_null(NodePath(layer_name)) as Node2D
		if layer == null:
			continue
		for child: Node in layer.get_children():
			var piece: Polygon2D = child as Polygon2D
			if piece == null or not piece.visible:
				continue
			var cell: Variant = piece.get_meta("edge_cell", null)
			if cell is Vector2i and not padded.has_point(cell):
				continue
			# Solo tapa lo que se dibuja por delante en el Y-sort; los muros
			# traseros se dibujan antes que el jugador y no lo ocultan.
			if piece.global_position.y <= feet.y:
				continue
			if _piece_bounds(piece).intersects(sprite_rect):
				return true
	return false


## Caja en coordenadas de mundo de una pieza de muro. Los polígonos no se
## rotan ni escalan, así que basta desplazar su caja local por la posición.
func _piece_bounds(piece: Polygon2D) -> Rect2:
	var points: PackedVector2Array = piece.polygon
	if points.is_empty():
		return Rect2()
	var min_p: Vector2 = points[0]
	var max_p: Vector2 = points[0]
	for point: Vector2 in points:
		min_p.x = minf(min_p.x, point.x)
		min_p.y = minf(min_p.y, point.y)
		max_p.x = maxf(max_p.x, point.x)
		max_p.y = maxf(max_p.y, point.y)
	var bounds := Rect2(min_p, max_p - min_p)
	bounds.position += piece.global_position
	return bounds


func is_occlusion_mask_enabled() -> bool:
	return _occlusion_mask_enabled


## Actualiza la línea de corte del modo legacy mientras el jugador camina.
## Las aristas usan un plano horizontal fijo y no necesitan este uniform.
func update_occlusion_cut(cut_y: float) -> void:
	if not _occlusion_mask_enabled or _wall_shader_mat == null:
		return
	if absf(cut_y - _slice_cut_y) < 0.5:
		return
	_slice_cut_y = cut_y
	_wall_shader_mat.set_shader_parameter("slice_cut_y", cut_y)


func _apply_occlusion_params() -> void:
	var active: bool = _occlusion_mask_enabled and _occlusion_footprint.size != Vector2i.ZERO
	var base_min: Vector2 = Vector2(_occlusion_footprint.position)
	var base_max: Vector2 = Vector2(_occlusion_footprint.end)
	# Tejado: se oculta entero sobre la huella (con una celda de margen para el
	# alero y el texture_origin).
	if _roof_shader_mat != null:
		var roof_min: Vector2 = base_min - Vector2.ONE
		var roof_max: Vector2 = base_max + Vector2.ONE
		var roof_origin: Vector2 = Vector2.ZERO
		if roof_layer != null:
			roof_origin = roof_layer.to_global(roof_layer.map_to_local(Vector2i.ZERO))
		_roof_shader_mat.set_shader_parameter("occlusion_mask_enabled", active)
		_roof_shader_mat.set_shader_parameter("occlusion_visible", 0.0 if active else 1.0)
		_roof_shader_mat.set_shader_parameter("occlusion_mask_min", roof_min)
		_roof_shader_mat.set_shader_parameter("occlusion_mask_max", roof_max)
		_roof_shader_mat.set_shader_parameter("occlusion_mask_origin", roof_origin)
		_roof_shader_mat.set_shader_parameter("occlusion_mask_half_w", IsoConfig.HALF_W)
		_roof_shader_mat.set_shader_parameter("occlusion_mask_half_h", IsoConfig.HALF_H)
	# Muros: dentro de la huella (margen de una celda porque las piezas se anclan
	# a media celda fuera del rombo lógico).
	var wall_origin: Vector2 = Vector2.ZERO
	if walls_layer != null:
		wall_origin = walls_layer.to_global(walls_layer.map_to_local(Vector2i.ZERO))
	var slice_min: Vector2 = base_min - Vector2.ONE
	var slice_max: Vector2 = base_max + Vector2.ONE
	# Legacy (TileMapLayer): corte por línea de pantalla; sus UV son de atlas.
	if _wall_shader_mat != null:
		_wall_shader_mat.set_shader_parameter("slice_enabled", active)
		_wall_shader_mat.set_shader_parameter("slice_height_mode", false)
		_wall_shader_mat.set_shader_parameter("slice_cut_y", _slice_cut_y)
		_wall_shader_mat.set_shader_parameter("slice_min", slice_min)
		_wall_shader_mat.set_shader_parameter("slice_max", slice_max)
		_wall_shader_mat.set_shader_parameter("slice_origin", wall_origin)
		_wall_shader_mat.set_shader_parameter("slice_half_w", IsoConfig.HALF_W)
		_wall_shader_mat.set_shader_parameter("slice_half_h", IsoConfig.HALF_H)
	# Aristas: plano horizontal real (UV), igual en las cuatro caras.
	if _edge_wall_shader_mat != null:
		_edge_wall_shader_mat.set_shader_parameter("slice_enabled", active)
		_edge_wall_shader_mat.set_shader_parameter("slice_height_mode", true)
		_edge_wall_shader_mat.set_shader_parameter("slice_keep_frac", WALL_CUT_KEEP_FRACTION)
		_edge_wall_shader_mat.set_shader_parameter("slice_min", slice_min)
		_edge_wall_shader_mat.set_shader_parameter("slice_max", slice_max)
		_edge_wall_shader_mat.set_shader_parameter("slice_origin", wall_origin)
		_edge_wall_shader_mat.set_shader_parameter("slice_half_w", IsoConfig.HALF_W)
		_edge_wall_shader_mat.set_shader_parameter("slice_half_h", IsoConfig.HALF_H)
	# Puertas: su sprite es de altura completa y sobresaldría del zócalo cortado.
	# La pieza de muro ya dibuja el hueco; al salir del corte se restaura.
	if y_sort_root != null:
		for child: Node in y_sort_root.get_children():
			if child.has_method("set_occlusion_cut"):
				child.call("set_occlusion_cut", active)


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
	return _edge_wall_shader_mat if _edge_wall_shader_mat != null else _wall_shader_mat


## Escribe un parámetro en los dos materiales de muro (legacy y aristas) para
## que el cutaway interior, la escalera y la oclusión sigan sincronizados.
func _set_wall_shader_param(param: StringName, value: Variant) -> void:
	if _wall_shader_mat != null:
		_wall_shader_mat.set_shader_parameter(param, value)
	if _edge_wall_shader_mat != null and _edge_wall_shader_mat != _wall_shader_mat:
		_edge_wall_shader_mat.set_shader_parameter(param, value)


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
